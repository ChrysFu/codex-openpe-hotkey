import Foundation

enum ServerTokenStore {
    private static let lock = NSLock()
    private static var cachedToken: String?

    static var exists: Bool {
        FileManager.default.fileExists(atPath: tokenFile.path)
    }

    static func string() -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let cachedToken { return cachedToken }
        guard let token = try? String(contentsOf: tokenFile, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty else {
            return nil
        }
        cachedToken = token
        return token
    }

    static func replaceWithRandomToken() throws -> String {
        let token = try KeychainStore.randomToken()
        try set(token)
        return token
    }

    static func getOrCreate() throws -> String {
        if let token = string() { return token }
        return try replaceWithRandomToken()
    }

    private static func set(_ token: String) throws {
        lock.lock()
        defer { lock.unlock() }
        let directory = tokenFile.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try (token + "\n").write(to: tokenFile, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: tokenFile.path
        )
        cachedToken = token
    }

    private static var tokenFile: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CodexOpenPEHotkey/server-token")
    }
}
