import Foundation
import LocalAuthentication
import Security
import CodexOpenPEHotkeyCore

enum KeychainStore {
    private struct Identifier: Hashable {
        let service: String
        let account: String
    }

    private static let operationLock = NSRecursiveLock()
    private static let values = SecretValueCache<Identifier, String>()
    private static var noninteractiveFailures = Set<Identifier>()

    static func string(service: String, account: String) -> String? {
        operationLock.lock()
        defer { operationLock.unlock() }
        let identifier = Identifier(service: service, account: account)
        return values.value(for: identifier) {
            readString(service: service, account: account)
        }
    }

    static func contains(service: String, account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        return SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess
    }

    static func stringWithoutUserInteraction(service: String, account: String) -> String? {
        operationLock.lock()
        defer { operationLock.unlock() }
        let identifier = Identifier(service: service, account: account)
        if let cached = values.valueIfPresent(for: identifier) { return cached }
        if noninteractiveFailures.contains(identifier) { return nil }

        let context = LAContext()
        context.interactionNotAllowed = true
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationContext as String: context,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUIFail
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            noninteractiveFailures.insert(identifier)
            return nil
        }
        noninteractiveFailures.remove(identifier)
        values.store(value, for: identifier)
        return value
    }

    private static func readString(service: String, account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ value: String, service: String, account: String) throws {
        guard let data = value.data(using: .utf8), !data.isEmpty else {
            throw KeychainStoreError.emptyValue
        }
        operationLock.lock()
        defer { operationLock.unlock() }

        let access = try applicationAccess(label: service)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccess as String: access
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            noninteractiveFailures.remove(Identifier(service: service, account: account))
            values.store(value, for: Identifier(service: service, account: account))
            return
        }
        guard updateStatus == errSecItemNotFound else {
            throw KeychainStoreError.securityStatus(updateStatus)
        }

        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccess as String] = access
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainStoreError.securityStatus(addStatus)
        }
        noninteractiveFailures.remove(Identifier(service: service, account: account))
        values.store(value, for: Identifier(service: service, account: account))
    }

    static func randomToken(byteCount: Int = 32) throws -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else {
            throw KeychainStoreError.securityStatus(status)
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func applicationAccess(label: String) throws -> SecAccess {
        var trustedApplication: SecTrustedApplication?
        let trustedStatus = SecTrustedApplicationCreateFromPath(nil, &trustedApplication)
        guard trustedStatus == errSecSuccess, let trustedApplication else {
            throw KeychainStoreError.securityStatus(trustedStatus)
        }

        let trustedApplications: NSArray = [trustedApplication]
        var access: SecAccess?
        let accessStatus = SecAccessCreate(label as NSString, trustedApplications, &access)
        guard accessStatus == errSecSuccess, let access else {
            throw KeychainStoreError.securityStatus(accessStatus)
        }
        return access
    }
}

enum KeychainStoreError: LocalizedError {
    case emptyValue
    case securityStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .emptyValue:
            return "A Keychain value must not be empty"
        case .securityStatus(let status):
            return "Keychain operation failed (OSStatus \(status))"
        }
    }
}
