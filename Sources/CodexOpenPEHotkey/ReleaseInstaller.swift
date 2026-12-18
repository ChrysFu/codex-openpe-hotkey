import AppKit
import ApplicationServices
import CodexOpenPEHotkeyCore
import Darwin
import Foundation

struct SetupConfiguration {
    let provider: ModelProvider
    let apiKey: String
    let baseURL: String
    let model: String
    let language: String
    let progressLanguage: String
    let hotKey: String
    let timeoutSeconds: Int
    let launchAtLogin: Bool
}

struct StoredSetupConfiguration {
    let baseURL: String
    let model: String
    let language: String
    let progressLanguage: String
    let hotKey: String
    let timeoutSeconds: Int
    let launchAtLogin: Bool
    let hasAPIKey: Bool
}

struct SetupResult {
    let hotKeyDisplayName: String
    let pluginInstalled: Bool
    let serverHealthy: Bool
}

enum ReleaseInstaller {
    static let releaseVersion = "0.6.0"
    static let apiKeyService = "com.openpe.promptenhancer.api-key"

    private static let fileManager = FileManager.default
    private static let marketplaceName = "codex-openpe-hotkey"
    private static let pluginSelector = "codex-openpe-hotkey@codex-openpe-hotkey"

    static var isPackagedRelease: Bool {
        bundledOpenPEServer != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    static var requiresSetup: Bool {
        !hasConfigurationFiles ||
            (configuredProviderRequiresAPIKey && storedAPIKeyForCurrentConfiguration() == nil) ||
            !ServerTokenStore.exists
    }

    static var hasConfigurationFiles: Bool {
        fileManager.fileExists(atPath: configurationFile.path) &&
            fileManager.fileExists(atPath: installationMarker.path)
    }

    private static var configuredProviderRequiresAPIKey: Bool {
        guard let contents = try? String(contentsOf: configurationFile, encoding: .utf8) else {
            return true
        }
        let baseURL = OpenPEEnvironmentDocument(serialized: contents).values["OPENPE_BASE_URL"] ?? ""
        return ModelProvider.detect(baseURL: baseURL).requiresAPIKey
    }

    static var currentConfiguration: StoredSetupConfiguration {
        loadCurrentConfiguration(checkAPIKey: true)
    }

    static var currentRuntimeConfiguration: StoredSetupConfiguration {
        loadCurrentConfiguration(checkAPIKey: false)
    }

    private static func loadCurrentConfiguration(checkAPIKey: Bool) -> StoredSetupConfiguration {
        let document = (try? String(contentsOf: configurationFile, encoding: .utf8))
            .map(OpenPEEnvironmentDocument.init(serialized:))
        let values = document?.values ?? [:]
        let hotKeyPlist = launchAgentsDirectory
            .appendingPathComponent("com.openpe.promptenhancer.hotkey.plist")
        let plist = (try? Data(contentsOf: hotKeyPlist)).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
        let environment = plist?["EnvironmentVariables"] as? [String: String]
        let timeoutText = values["OPENPE_TIMEOUT"]?.trimmingCharacters(in: CharacterSet(charactersIn: "sS"))
        let launchAtLogin = (plist?["RunAtLoad"] as? Bool) ?? true
        let rawHotKey = environment?["OPENPE_HOTKEY"] ?? HotKeyShortcut.defaultMacOS.displayName
        let displayHotKey = (try? HotKeyShortcut(rawHotKey).displayName) ?? rawHotKey
        let baseURL = values["OPENPE_BASE_URL"] ?? ModelProvider.openAI.defaultBaseURL
        let provider = ModelProvider.detect(baseURL: baseURL)
        let hasAPIKey = checkAPIKey && hasStoredAPIKey(provider: provider, baseURL: baseURL)
        return StoredSetupConfiguration(
            baseURL: baseURL,
            model: values["OPENPE_MODEL"] ?? ModelProvider.openAI.defaultModel,
            language: values["OPENPE_LANGUAGE"] ?? defaultLanguage,
            progressLanguage: environment?["OPENPE_PROGRESS_LANGUAGE"] ?? defaultLanguage,
            hotKey: displayHotKey,
            timeoutSeconds: Int(timeoutText ?? "") ?? 60,
            launchAtLogin: launchAtLogin,
            hasAPIKey: hasAPIKey
        )
    }

    static func storedAPIKey(provider: ModelProvider, baseURL: String) -> String? {
        let account = NSUserName()
        let primaryService = primaryAPIKeyService(provider: provider, baseURL: baseURL)
        if KeychainStore.contains(service: primaryService, account: account) {
            return KeychainStore.string(service: primaryService, account: account)
        }
        let legacyScopedService = legacyScopedAPIKeyService(provider: provider, baseURL: baseURL)
        if KeychainStore.contains(service: legacyScopedService, account: account) {
            return KeychainStore.string(service: legacyScopedService, account: account)
        }
        let current = currentRuntimeConfiguration
        guard ModelProvider.detect(baseURL: current.baseURL) == provider,
              ModelProvider.normalizeBaseURL(current.baseURL) == ModelProvider.normalizeBaseURL(baseURL) else {
            return nil
        }
        return KeychainStore.string(service: apiKeyService, account: account)
    }

    static func hasStoredAPIKey(provider: ModelProvider, baseURL: String) -> Bool {
        let account = NSUserName()
        if KeychainStore.contains(
            service: primaryAPIKeyService(provider: provider, baseURL: baseURL),
            account: account
        ) || KeychainStore.contains(
            service: legacyScopedAPIKeyService(provider: provider, baseURL: baseURL),
            account: account
        ) {
            return true
        }
        let current = currentRuntimeConfiguration
        guard ModelProvider.detect(baseURL: current.baseURL) == provider,
              ModelProvider.normalizeBaseURL(current.baseURL) == ModelProvider.normalizeBaseURL(baseURL) else {
            return false
        }
        return KeychainStore.contains(service: apiKeyService, account: account)
    }

    static func storedAPIKeyWithoutUserInteraction(provider: ModelProvider, baseURL: String) -> String? {
        let account = NSUserName()
        let primaryService = primaryAPIKeyService(provider: provider, baseURL: baseURL)
        guard KeychainStore.contains(service: primaryService, account: account) else { return nil }
        return KeychainStore.stringWithoutUserInteraction(service: primaryService, account: account)
    }

    static func relaunchFromInstalledLocationIfNeeded() throws -> Bool {
        let currentBundle = Bundle.main.bundleURL.standardizedFileURL
        let path = currentBundle.path
        if path.hasPrefix("/Applications/") || path.hasPrefix(homeApplicationsDirectory.path + "/") {
            return false
        }
        guard path.hasPrefix("/Volumes/") || path.contains("AppTranslocation") else {
            return false
        }

        try fileManager.createDirectory(
            at: homeApplicationsDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
        if fileManager.fileExists(atPath: installedBundleURL.path) {
            var resultingURL: NSURL?
            try fileManager.trashItem(at: installedBundleURL, resultingItemURL: &resultingURL)
        }
        try fileManager.copyItem(at: currentBundle, to: installedBundleURL)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = [installedBundleURL.path, "--args", "--setup"]
        try process.run()
        return true
    }

    static func install(
        configuration: SetupConfiguration,
        progress: @escaping (String) -> Void
    ) throws -> SetupResult {
        guard let serverBinary = bundledOpenPEServer,
              fileManager.isExecutableFile(atPath: serverBinary.path) else {
            throw ReleaseInstallerError.bundledServerMissing
        }
        let shortcut = try HotKeyShortcut(configuration.hotKey)
        guard let baseURL = URL(string: configuration.baseURL),
              baseURL.scheme == "https" || baseURL.scheme == "http" else {
            throw ReleaseInstallerError.invalidBaseURL
        }
        guard !configuration.apiKey.isEmpty, !configuration.model.isEmpty else {
            throw ReleaseInstallerError.missingRequiredValue
        }

        progress("Saving credentials securely...")
        let account = NSUserName()
        if configuration.apiKey != "local-openai-compatible" {
            try KeychainStore.set(
                configuration.apiKey,
                service: primaryAPIKeyService(
                    provider: configuration.provider,
                    baseURL: configuration.baseURL
                ),
                account: account
            )
        }
        _ = try ServerTokenStore.replaceWithRandomToken()

        progress("Writing local configuration...")
        try writeConfiguration(configuration)
        try installRuntimeFiles(
            hotKey: shortcut.displayName,
            progressLanguage: configuration.progressLanguage,
            launchAtLogin: configuration.launchAtLogin
        )

        progress("Installing the Codex Plugin and Skill...")
        let pluginInstalled = fileManager.fileExists(atPath: installationMarker.path)
            ? true
            : try installCodexPlugin()

        progress("Starting the local model service...")
        try OpenPEServerController.shared.restart()
        progress("Verifying prompt enhancement...")
        try verifyPromptEnhancement(timeout: TimeInterval(configuration.timeoutSeconds + 5))
        try writeInstallationMarker()

        return SetupResult(
            hotKeyDisplayName: shortcut.displayName,
            pluginInstalled: pluginInstalled,
            serverHealthy: true
        )
    }

    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func resetAccessibilityPermission() throws {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier, !bundleIdentifier.isEmpty else {
            throw ReleaseInstallerError.bundleIdentifierMissing
        }
        _ = try run(URL(fileURLWithPath: "/usr/bin/tccutil"), [
            "reset", "Accessibility", bundleIdentifier
        ])
    }

    static func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    static func isServerHealthy() -> Bool {
        guard let result = try? run(URL(fileURLWithPath: "/usr/bin/curl"), [
            "--fail", "--silent", "--show-error", "--max-time", "2",
            "http://127.0.0.1:18980/healthz"
        ]) else { return false }
        return result.status == 0
    }

    private static func verifyPromptEnhancement(timeout: TimeInterval) throws {
        guard let token = ServerTokenStore.string(), !token.isEmpty,
              let url = URL(string: "http://127.0.0.1:18980/v1/prompt-enhance") else {
            throw ReleaseInstallerError.promptEnhancementVerificationFailed
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(EnhancementRequest(
            prompt: "Rewrite this as a clear test instruction."
        ))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let semaphore = DispatchSemaphore(value: 0)
        let resultLock = NSLock()
        var verificationSucceeded = false
        URLSession.shared.dataTask(with: request) { data, response, _ in
            defer { semaphore.signal() }
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let data,
                  let payload = try? JSONDecoder().decode(EnhancementResponse.self, from: data),
                  !payload.enhancedPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return
            }
            resultLock.lock()
            verificationSucceeded = true
            resultLock.unlock()
        }.resume()
        let completed = semaphore.wait(timeout: .now() + timeout + 1) == .success
        resultLock.lock()
        let succeeded = verificationSucceeded
        resultLock.unlock()
        guard completed, succeeded else {
            throw ReleaseInstallerError.promptEnhancementVerificationFailed
        }
    }

    private static var homeApplicationsDirectory: URL {
        fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
    }

    private static var installedBundleURL: URL {
        homeApplicationsDirectory.appendingPathComponent("OpenPE Hotkey.app", isDirectory: true)
    }

    private static var supportDirectory: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CodexOpenPEHotkey", isDirectory: true)
    }

    private static var logsDirectory: URL {
        fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs", isDirectory: true)
    }

    private static var launchAgentsDirectory: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
    }

    static var configurationFileURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/openpe/.env", isDirectory: false)
    }

    private static var configurationFile: URL { configurationFileURL }

    private static var installationMarker: URL {
        supportDirectory.appendingPathComponent("installed-version")
    }

    private static var defaultLanguage: String {
        Locale.current.identifier.lowercased().hasPrefix("zh") ? "zh" : "en"
    }

    private static func storedAPIKeyForCurrentConfiguration() -> String? {
        let settings = currentConfiguration
        return storedAPIKey(
            provider: ModelProvider.detect(baseURL: settings.baseURL),
            baseURL: settings.baseURL
        )
    }

    private static func primaryAPIKeyService(provider: ModelProvider, baseURL: String) -> String {
        "\(apiKeyService).app-v2.\(provider.rawValue).\(endpointHash(baseURL))"
    }

    private static func legacyScopedAPIKeyService(provider: ModelProvider, baseURL: String) -> String {
        "\(apiKeyService).\(provider.rawValue).\(endpointHash(baseURL))"
    }

    private static func endpointHash(_ baseURL: String) -> String {
        var endpointHash: UInt64 = 1_469_598_103_934_665_603
        for byte in ModelProvider.normalizeBaseURL(baseURL).lowercased().utf8 {
            endpointHash ^= UInt64(byte)
            endpointHash &*= 1_099_511_628_211
        }
        return String(endpointHash, radix: 16)
    }

    private static var bundledOpenPEServer: URL? {
        Bundle.main.url(forResource: "openpe-server", withExtension: nil)
    }

    private static func writeConfiguration(_ configuration: SetupConfiguration) throws {
        let directory = configurationFile.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [
            .posixPermissions: 0o700
        ])
        let systemPrompt = PromptDetail.systemInstruction
        let values = [
            "OPENPE_BASE_URL=\(configuration.baseURL)",
            "OPENPE_MODEL=\(configuration.model)",
            "OPENPE_LANGUAGE=\(configuration.language)",
            "OPENPE_TIMEOUT=\(configuration.timeoutSeconds)s",
            "OPENPE_SYSTEM_PROMPT=\"\(escapeEnvironmentValue(systemPrompt))\""
        ]
        try (values.joined(separator: "\n") + "\n").write(
            to: configurationFile,
            atomically: true,
            encoding: .utf8
        )
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configurationFile.path)
    }

    private static func writeInstallationMarker() throws {
        try (releaseVersion + "\n").write(
            to: installationMarker,
            atomically: true,
            encoding: .utf8
        )
        try fileManager.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: installationMarker.path
        )
    }

    private static func installRuntimeFiles(
        hotKey: String,
        progressLanguage: String,
        launchAtLogin: Bool
    ) throws {
        try fileManager.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: launchAgentsDirectory, withIntermediateDirectories: true)

        let executable = Bundle.main.executableURL?.path ?? ""
        guard !executable.isEmpty else { throw ReleaseInstallerError.bundleExecutableMissing }
        let hotKeyPlist: [String: Any] = [
            "Label": "com.openpe.promptenhancer.hotkey",
            "ProgramArguments": [executable, "--background"],
            "EnvironmentVariables": [
                "OPENPE_ALLOWED_BUNDLE_IDS": "com.openai.codex",
                "OPENPE_ENDPOINT": "http://127.0.0.1:18980/v1/prompt-enhance",
                "OPENPE_HOTKEY_TIMEOUT_SECONDS": "75",
                "OPENPE_HOTKEY": hotKey,
                "OPENPE_PROGRESS_LANGUAGE": progressLanguage
            ],
            "RunAtLoad": launchAtLogin,
            "KeepAlive": launchAtLogin,
            "ProcessType": "Interactive",
            "StandardOutPath": logsDirectory.appendingPathComponent("openpe-hotkey.log").path,
            "StandardErrorPath": logsDirectory.appendingPathComponent("openpe-hotkey-error.log").path
        ]
        try writePlist(hotKeyPlist, named: "com.openpe.promptenhancer.hotkey.plist")
        try setHotKeyLaunchPolicy(enabled: launchAtLogin)
    }

    static func migrateHotKeyLaunchAgentIfNeeded() throws -> Bool {
        if ProcessInfo.processInfo.environment["OPENPE_PRESERVE_LEGACY_SERVER_AGENT"] == "1" {
            return false
        }
        let name = "com.openpe.promptenhancer.hotkey.plist"
        let url = launchAgentsDirectory.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url),
              var plist = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
              ) as? [String: Any],
              let executable = Bundle.main.executableURL?.path else {
            return false
        }
        let expected = [executable, "--background"]
        guard let currentArguments = plist["ProgramArguments"] as? [String],
              let currentExecutable = currentArguments.first,
              ["OpenPEHotkey", "OpenPEHotkeyPreview"].contains(
                URL(fileURLWithPath: currentExecutable).lastPathComponent
              ) else {
            return false
        }
        if currentArguments == expected { return false }
        plist["ProgramArguments"] = expected
        let updated = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try updated.write(to: url, options: .atomic)
        return true
    }

    private static func setHotKeyLaunchPolicy(enabled: Bool) throws {
        let action = enabled ? "enable" : "disable"
        _ = try run(URL(fileURLWithPath: "/bin/launchctl"), [
            action, "gui/\(getuid())/com.openpe.promptenhancer.hotkey"
        ])
    }

    private static func writePlist(_ value: [String: Any], named name: String) throws {
        let data = try PropertyListSerialization.data(
            fromPropertyList: value,
            format: .xml,
            options: 0
        )
        try data.write(to: launchAgentsDirectory.appendingPathComponent(name), options: .atomic)
    }

    private static func installCodexPlugin() throws -> Bool {
        guard let codex = locateCodexCLI() else { throw ReleaseInstallerError.codexCLIMissing }
        guard let marketplace = Bundle.main.url(
            forResource: "CodexPlugin",
            withExtension: nil
        ) else {
            throw ReleaseInstallerError.bundledPluginMissing
        }
        let list = try run(codex, ["plugin", "marketplace", "list", "--json"])
        let marketplaceExists = list.output.contains("\"name\": \"\(marketplaceName)\"") ||
            list.output.contains("\"name\":\"\(marketplaceName)\"")
        if marketplaceExists {
            _ = try? run(codex, ["plugin", "marketplace", "remove", marketplaceName, "--json"])
        }
        _ = try run(codex, ["plugin", "marketplace", "add", marketplace.path, "--json"])

        let addResult = try? run(codex, ["plugin", "add", pluginSelector, "--json"])
        if addResult == nil {
            let installed = try run(codex, ["plugin", "list", "--json"])
            guard installed.output.contains("\"pluginId\": \"\(pluginSelector)\"") ||
                    installed.output.contains("\"pluginId\":\"\(pluginSelector)\"") else {
                throw ReleaseInstallerError.pluginInstallationFailed
            }
        }
        return true
    }

    private static func locateCodexCLI() -> URL? {
        var candidates = [
            "/Applications/Codex.app/Contents/Resources/codex",
            "/Applications/ChatGPT.app/Contents/Resources/codex",
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications/Codex.app/Contents/Resources/codex").path,
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications/ChatGPT.app/Contents/Resources/codex").path,
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent(".codex/plugins/.plugin-appserver/codex").path,
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex"
        ]
        let pathEntries = ProcessInfo.processInfo.environment["PATH"]?.split(separator: ":") ?? []
        candidates.append(contentsOf: pathEntries.map { "\($0)/codex" })
        return candidates.lazy
            .map(URL.init(fileURLWithPath:))
            .first(where: { fileManager.isExecutableFile(atPath: $0.path) })
    }


    @discardableResult
    private static func run(_ executable: URL, _ arguments: [String]) throws -> ProcessResult {
        let process = Process()
        let output = Pipe()
        let error = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = error
        try process.run()
        let errors = error.fileHandleForReading
        let captured = DispatchGroup()
        captured.enter()
        let errorData = NSMutableData()
        DispatchQueue.global(qos: .utility).async {
            errorData.append(errors.readDataToEndOfFile())
            captured.leave()
        }
        let standardOutput = String(
            data: output.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
        ) ?? ""
        process.waitUntilExit()
        captured.wait()
        let standardError = String(
            data: errorData as Data,
            encoding: .utf8
        ) ?? ""
        let result = ProcessResult(status: process.terminationStatus, output: standardOutput)
        guard result.status == 0 else {
            throw ReleaseInstallerError.commandFailed(
                executable.lastPathComponent,
                standardError.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
        return result
    }

    private static func escapeEnvironmentValue(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

}

private struct ProcessResult {
    let status: Int32
    let output: String
}

enum ReleaseInstallerError: LocalizedError {
    case bundledServerMissing
    case bundledPluginMissing
    case bundleExecutableMissing
    case bundleIdentifierMissing
    case codexCLIMissing
    case invalidBaseURL
    case missingRequiredValue
    case pluginInstallationFailed
    case backgroundServicesUnavailable
    case serverHealthCheckFailed
    case promptEnhancementVerificationFailed
    case commandFailed(String, String)

    var errorDescription: String? {
        switch self {
        case .bundledServerMissing:
            return "The release does not contain the bundled openpe-server binary."
        case .bundledPluginMissing:
            return "The release does not contain the bundled Codex Plugin and Skill."
        case .bundleExecutableMissing:
            return "The installed application executable could not be resolved."
        case .bundleIdentifierMissing:
            return "The installed application bundle identifier could not be resolved."
        case .codexCLIMissing:
            return "Codex desktop is required. Install or update Codex, then run setup again."
        case .invalidBaseURL:
            return "The API base URL must be an absolute HTTP or HTTPS URL."
        case .missingRequiredValue:
            return "API key and model are required."
        case .pluginInstallationFailed:
            return "The Codex Plugin could not be installed or verified."
        case .backgroundServicesUnavailable:
            return "The OpenPE background services did not remain loaded. Open the app again to repair them."
        case .serverHealthCheckFailed:
            return "The bundled openPE server did not pass its local health check."
        case .promptEnhancementVerificationFailed:
            return "The local service started, but it could not generate an optimized instruction."
        case .commandFailed(let command, let message):
            return "\(command) failed: \(message.isEmpty ? "unknown error" : message)"
        }
    }
}
