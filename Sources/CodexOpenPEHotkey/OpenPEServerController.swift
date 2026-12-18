import CodexOpenPEHotkeyCore
import Foundation

final class OpenPEServerController {
    static let shared = OpenPEServerController()

    private let lock = NSLock()
    private var process: Process?

    private init() {}

    func ensureRunning() throws {
        lock.lock()
        defer { lock.unlock() }

        if ProcessInfo.processInfo.environment["OPENPE_PRESERVE_LEGACY_SERVER_AGENT"] == "1",
           ReleaseInstaller.isServerHealthy() {
            return
        }
        let retiredLegacyAgent = retireLegacyServerAgent()
        if process?.isRunning == true, ReleaseInstaller.isServerHealthy() { return }
        if !retiredLegacyAgent, ReleaseInstaller.isServerHealthy() { return }
        stopOwnedProcess()
        try startProcess()
        guard waitForHealth() else {
            stopOwnedProcess()
            throw ReleaseInstallerError.serverHealthCheckFailed
        }
    }

    func restart() throws {
        lock.lock()
        defer { lock.unlock() }

        stopOwnedProcess()
        _ = retireLegacyServerAgent()
        try startProcess()
        guard waitForHealth() else {
            stopOwnedProcess()
            throw ReleaseInstallerError.serverHealthCheckFailed
        }
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        stopOwnedProcess()
    }

    private func startProcess() throws {
        guard let server = Bundle.main.url(forResource: "openpe-server", withExtension: nil),
              FileManager.default.isExecutableFile(atPath: server.path) else {
            throw ReleaseInstallerError.bundledServerMissing
        }
        let settings = ReleaseInstaller.currentRuntimeConfiguration
        let provider = ModelProvider.detect(baseURL: settings.baseURL)
        let apiKey = provider.requiresAPIKey
            ? ReleaseInstaller.storedAPIKeyWithoutUserInteraction(provider: provider, baseURL: settings.baseURL)
            : "local-openai-compatible"
        guard let apiKey, !apiKey.isEmpty else {
            throw ReleaseInstallerError.missingRequiredValue
        }

        let serverToken = try ServerTokenStore.getOrCreate()

        let child = Process()
        child.executableURL = server
        child.arguments = ["--listen", "127.0.0.1:18980"]
        var environment = ProcessInfo.processInfo.environment
        environment["OPENPE_API_KEY"] = apiKey
        environment["OPENPE_SERVER_TOKEN"] = serverToken
        environment["OPENPE_SYSTEM_PROMPT"] = PromptDetail.systemInstruction
        environment["OPENPE_ENV_FILE"] = ReleaseInstaller.configurationFileURL.path
        child.environment = environment
        child.standardOutput = try logHandle(named: "openpe-server.log")
        child.standardError = try logHandle(named: "openpe-server-error.log")
        try child.run()
        process = child
    }

    private func stopOwnedProcess() {
        guard let process else { return }
        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
        }
        self.process = nil
    }

    @discardableResult
    private func retireLegacyServerAgent() -> Bool {
        let domain = "gui/\(getuid())"
        let label = "com.openpe.promptenhancer.server"
        let legacyPlist = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
        let existed = FileManager.default.fileExists(atPath: legacyPlist.path)
        let launchctl = Process()
        launchctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        launchctl.arguments = ["bootout", "\(domain)/\(label)"]
        try? launchctl.run()
        launchctl.waitUntilExit()

        try? FileManager.default.removeItem(at: legacyPlist)
        return existed
    }

    private func waitForHealth() -> Bool {
        for _ in 0..<20 {
            if ReleaseInstaller.isServerHealthy() { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }

    private func logHandle(named name: String) throws -> FileHandle {
        let directory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        return handle
    }
}
