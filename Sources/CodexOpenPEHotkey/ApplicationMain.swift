import AppKit
import CodexOpenPEHotkeyCore

enum LaunchMode {
    static func isBackground(arguments: [String], environment: [String: String]) -> Bool {
        arguments.contains("--background") ||
            environment["XPC_SERVICE_NAME"] == "com.openpe.promptenhancer.hotkey"
    }
}

@main
enum ApplicationMain {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--list-models") {
            listModels()
            return
        }
        let application = NSApplication.shared
        let delegate = AppDelegate(arguments: CommandLine.arguments)
        application.delegate = delegate
        let background = LaunchMode.isBackground(
            arguments: CommandLine.arguments,
            environment: ProcessInfo.processInfo.environment
        )
        application.setActivationPolicy(background ? .accessory : .regular)
        application.run()
        withExtendedLifetime(delegate) {}
    }

    private static func listModels() {
        let settings = ReleaseInstaller.currentRuntimeConfiguration
        let provider = ModelProvider.detect(baseURL: settings.baseURL)
        let key = provider.requiresAPIKey
            ? ReleaseInstaller.storedAPIKey(provider: provider, baseURL: settings.baseURL) : ""
        guard let key else { print("Provider authorization required"); exit(2) }
        ProviderAPIClient().fetchModels(baseURL: settings.baseURL, apiKey: key, timeout: 20) { result in
            switch result {
            case .success(let models):
                for name in models where name.range(of: #"^[a-zA-Z0-9._:/-]{1,120}$"#, options: .regularExpression) != nil {
                    print(name)
                }
                exit(0)
            case .failure:
                print("Model lookup failed")
                exit(1)
            }
        }
        dispatchMain()
    }
}
