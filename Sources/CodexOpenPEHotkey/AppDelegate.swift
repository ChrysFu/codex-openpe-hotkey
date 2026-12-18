import AppKit
import CodexOpenPEHotkeyCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let arguments: [String]
    private var hotKeyController: HotKeyController?
    private var dashboardWindowController: DashboardWindowController?
    private var dashboardModel: DashboardModel?
    private var updateChecker: UpdateChecker?
    private var statusItem: NSStatusItem?
    private var serviceEnabled = true
    private var serverHealthy = false
    private var trusted = AXIsProcessTrusted()
    private var healthTimer: Timer?
    private var isBackgroundLaunch: Bool {
        LaunchMode.isBackground(arguments: arguments, environment: ProcessInfo.processInfo.environment)
    }

    init(arguments: [String]) { self.arguments = arguments }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if ReleaseInstaller.isPackagedRelease {
            do {
                if try ReleaseInstaller.relaunchFromInstalledLocationIfNeeded() {
                    NSApp.terminate(nil)
                    return
                }
            } catch {
                presentStartupError(error)
                return
            }
        }

        if activateExistingInstanceIfNeeded() {
            NSApp.terminate(nil)
            return
        }

        do {
            if try ReleaseInstaller.migrateHotKeyLaunchAgentIfNeeded() {
                Diagnostics.log("migrated hotkey LaunchAgent to background launch mode")
            }
        } catch {
            Diagnostics.log("LaunchAgent migration failed: \(error.localizedDescription)")
        }

        installObservers()
        installStatusItem()
        ensureServerRunning()
        healthTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshServerHealth() }
        }
        startHotKeyHelper(showErrors: !isBackgroundLaunch)

        if !isBackgroundLaunch || arguments.contains("--setup") { showDashboard() }
        else { NSApp.setActivationPolicy(.accessory) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showDashboard() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func activateExistingInstanceIfNeeded() -> Bool {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else { return false }
        let currentProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        guard let existing = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            .first(where: { $0.processIdentifier != currentProcessIdentifier && !$0.isTerminated }) else {
            return false
        }
        if !isBackgroundLaunch {
            existing.activate(options: [.activateAllWindows])
        }
        return true
    }

    private func startHotKeyHelper(showErrors: Bool) {
        hotKeyController?.stop()
        hotKeyController = nil
        guard serviceEnabled else { updateStatusMenu(); return }

        let stored = ReleaseInstaller.currentRuntimeConfiguration
        var environment = ProcessInfo.processInfo.environment
        environment["OPENPE_HOTKEY"] = stored.hotKey
        environment["OPENPE_PROGRESS_LANGUAGE"] = stored.progressLanguage
        environment["OPENPE_HOTKEY_TIMEOUT_SECONDS"] = String(max(stored.timeoutSeconds + 15, 20))

        do {
            let configuration = try RuntimeConfiguration(
                environment: environment,
                localeIdentifier: Locale.current.identifier,
                userName: NSUserName()
            )
            let controller = HotKeyController(configuration: configuration)
            controller.showProgress = { [weak self] text in
                self?.statusItem?.button?.title = text
            }
            try controller.start()
            hotKeyController = controller
            dashboardModel?.hotKeyAvailable = true
            let accessibilityState = AXIsProcessTrusted() ? "available" : "unavailable"
            Diagnostics.log("started with \(configuration.hotKeyShortcut.displayName); accessibility=\(accessibilityState)")
            let checker = UpdateChecker()
            checker.scheduleIfNeeded()
            updateChecker = checker
        } catch {
            dashboardModel?.hotKeyAvailable = false
            Diagnostics.log("startup failed: \(error.localizedDescription)")
            if showErrors { presentNonfatalError(error) }
        }
        updateStatusMenu()
    }

    private func showDashboard() {
        NSApp.setActivationPolicy(.regular)
        let model: DashboardModel
        let controller: DashboardWindowController
        if let existingModel = dashboardModel, let existingController = dashboardWindowController {
            model = existingModel
            controller = existingController
        } else {
            model = DashboardModel()
            controller = DashboardWindowController(model: model)
            dashboardModel = model
            dashboardWindowController = controller
        }
        model.serviceEnabled = serviceEnabled
        model.hotKeyAvailable = hotKeyController != nil
        model.refreshHealth()
        controller.showWindow(nil)
        controller.window?.center()
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func installObservers() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleReloadHotKey), name: .openPEReloadHotKey, object: nil)
        center.addObserver(self, selector: #selector(handleToggleService(_:)), name: .openPEToggleService, object: nil)
        center.addObserver(self, selector: #selector(restartServices), name: .openPERestartService, object: nil)
    }

    @objc private func handleReloadHotKey() { startHotKeyHelper(showErrors: true) }

    @objc private func handleToggleService(_ notification: Notification) {
        guard let enabled = notification.object as? Bool else { return }
        serviceEnabled = enabled
        if enabled { startHotKeyHelper(showErrors: true) }
        else {
            hotKeyController?.stop()
            hotKeyController = nil
            dashboardModel?.hotKeyAvailable = false
            updateStatusMenu()
        }
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "wand.and.stars", accessibilityDescription: "OpenPE Hotkey")
        item.button?.imagePosition = .imageLeading
        item.button?.toolTip = "OpenPE Hotkey"
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        updateStatusMenu()
    }

    private func ensureServerRunning() {
        guard ReleaseInstaller.hasConfigurationFiles else { return }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let healthy: Bool
            if ReleaseInstaller.isServerHealthy() {
                healthy = true
            } else {
                healthy = (try? OpenPEServerController.shared.ensureRunning()) != nil
            }
            DispatchQueue.main.async {
                self?.serverHealthy = healthy
                self?.dashboardModel?.serverHealthy = healthy
                self?.updateStatusMenu()
            }
        }
    }

    private func refreshServerHealth() {
        let current = AXIsProcessTrusted()
        if current != trusted {
            trusted = current
            dashboardModel?.accessibilityTrusted = current
            Diagnostics.log("permission changed; accessibility=\(current ? "available" : "unavailable")")
            updateStatusMenu()
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let healthy = ReleaseInstaller.isServerHealthy()
            DispatchQueue.main.async {
                self?.serverHealthy = healthy
                self?.dashboardModel?.serverHealthy = healthy
                self?.updateStatusMenu()
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refreshServerHealth()
        updateStatusMenu()
    }

    private func updateStatusMenu() {
        guard let menu = statusItem?.menu else { return }
        let chinese = Locale.current.identifier.lowercased().hasPrefix("zh")
        menu.removeAllItems()
        let state: String
        if !serviceEnabled {
            state = chinese ? "状态：已暂停" : "Status: Paused"
        } else if !trusted {
            state = chinese ? "状态：需要辅助功能权限" : "Status: Accessibility required"
        } else if !serverHealthy {
            state = chinese ? "状态：模型服务不可用" : "Status: Model service unavailable"
        } else if hotKeyController != nil {
            state = chinese ? "状态：快捷键已启用" : "Status: Hotkey enabled"
        } else {
            state = chinese ? "状态：快捷键不可用" : "Status: Hotkey unavailable"
        }
        let status = NSMenuItem(title: state, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(withTitle: chinese ? "打开设置" : "Open Settings", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(withTitle: serviceEnabled ? (chinese ? "暂停" : "Pause") : (chinese ? "启用" : "Enable"), action: #selector(toggleService), keyEquivalent: "")
        menu.addItem(withTitle: chinese ? "重启服务" : "Restart Services", action: #selector(restartServices), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: chinese ? "退出 OpenPE Hotkey" : "Quit OpenPE Hotkey", action: #selector(quit), keyEquivalent: "q")
        for item in menu.items where item.action != nil { item.target = self }
    }

    @objc private func openSettings() { showDashboard() }

    @objc private func toggleService() {
        serviceEnabled.toggle()
        dashboardModel?.serviceEnabled = serviceEnabled
        if serviceEnabled { startHotKeyHelper(showErrors: true) }
        else {
            hotKeyController?.stop()
            hotKeyController = nil
            dashboardModel?.hotKeyAvailable = false
            updateStatusMenu()
        }
    }

    @objc private func restartServices() {
        dashboardModel?.activity = .working(dashboardModel?.text("正在重启服务...", "Restarting services...") ?? "Restarting...")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try OpenPEServerController.shared.restart()
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.serverHealthy = true
                    self.startHotKeyHelper(showErrors: true)
                    self.dashboardModel?.activity = .success(
                        self.dashboardModel?.text("服务已重启。", "Services restarted.") ?? "Services restarted."
                    )
                    self.dashboardModel?.refreshHealth()
                }
            } catch {
                DispatchQueue.main.async {
                    self?.dashboardModel?.activity = .failure(error.localizedDescription)
                    self?.presentNonfatalError(error)
                }
            }
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func presentNonfatalError(_ error: Error) {
        NSSound.beep()
        if dashboardWindowController?.window?.isVisible == true {
            dashboardModel?.activity = .failure(error.localizedDescription)
        }
    }

    private func presentStartupError(_ error: Error) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyController?.stop()
        OpenPEServerController.shared.stop()
        healthTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }
}
