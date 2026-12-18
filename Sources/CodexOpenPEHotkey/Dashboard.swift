import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CodexOpenPEHotkeyCore
import SwiftUI

extension Notification.Name {
    static let openPEReloadHotKey = Notification.Name("OpenPEReloadHotKey")
    static let openPEToggleService = Notification.Name("OpenPEToggleService")
    static let openPERestartService = Notification.Name("OpenPERestartService")
}

@MainActor
final class DashboardModel: ObservableObject {
    enum Activity: Equatable {
        case idle
        case working(String)
        case success(String)
        case notice(String)
        case failure(String)
    }

    @Published var provider: ModelProvider
    @Published var baseURL: String
    @Published var model: String
    @Published var apiKey = ""
    @Published var outputLanguage: String
    @Published var progressLanguage: String
    @Published var timeoutSeconds: Int
    @Published var hotKey: String
    @Published var launchAtLogin: Bool
    @Published var serviceEnabled = true
    @Published var modelOptions: [String] = []
    @Published var activity: Activity = .idle
    @Published var serverHealthy = false
    @Published var detail = PromptDetail.current {
        didSet { PromptDetail.current = detail }
    }
    @Published var senseAttachments = PromptDetail.senseAttachments {
        didSet { PromptDetail.senseAttachments = senseAttachments }
    }
    @Published var showAdvanced = false
    @Published var accessibilityTrusted = AXIsProcessTrusted()
    @Published var hotKeyAvailable = false

    let usesChinese = Locale.current.identifier.lowercased().hasPrefix("zh")
    @Published var hasStoredAPIKey: Bool
    private let apiClient = ProviderAPIClient()
    private var healthTimer: Timer?
    private var modelFetchWorkItem: DispatchWorkItem?
    private var modelRequest: URLSessionDataTask?
    private var modelRequestID = UUID()

    init() {
        let stored = ReleaseInstaller.currentConfiguration
        provider = ModelProvider.detect(baseURL: stored.baseURL)
        baseURL = stored.baseURL
        model = stored.model
        outputLanguage = stored.language
        progressLanguage = stored.progressLanguage
        timeoutSeconds = stored.timeoutSeconds
        hotKey = stored.hotKey
        launchAtLogin = stored.launchAtLogin
        hasStoredAPIKey = stored.hasAPIKey
        refreshHealth()
        healthTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshHealth() }
        }
    }

    deinit {
        healthTimer?.invalidate()
        modelRequest?.cancel()
    }

    func selectProvider(_ newProvider: ModelProvider) {
        provider = newProvider
        apiKey = ""
        if newProvider == .custom {
            hasStoredAPIKey = false
            return
        }
        baseURL = newProvider.defaultBaseURL
        model = newProvider.defaultModel
        hasStoredAPIKey = ReleaseInstaller.hasStoredAPIKey(
            provider: newProvider,
            baseURL: baseURL
        )
        modelOptions = []
        activity = .idle
        modelRequest?.cancel()
        modelRequestID = UUID()
        if !newProvider.requiresAPIKey || hasStoredAPIKey || !apiKey.isEmpty {
            fetchModels(reportMissingKey: false)
        }
    }

    func fetchModels(reportMissingKey: Bool = true) {
        guard let key = effectiveAPIKey(requireForRemote: reportMissingKey) else { return }
        modelRequest?.cancel()
        let requestID = UUID()
        modelRequestID = requestID
        let requestedProvider = provider
        let requestedBaseURL = baseURL
        activity = .working(text("正在获取模型...", "Fetching models..."))
        modelRequest = apiClient.fetchModels(
            baseURL: baseURL,
            apiKey: key,
            timeout: TimeInterval(timeoutSeconds)
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                guard self.modelRequestID == requestID,
                      self.provider == requestedProvider,
                      self.baseURL == requestedBaseURL else { return }
                switch result {
                case .success(let models):
                    self.modelOptions = models
                    self.activity = .success(self.text("已获取 \(models.count) 个模型", "Found \(models.count) models"))
                case .failure(let error):
                    self.activity = .failure(self.localized(error))
                }
            }
        }
    }

    func apiKeyDidChange() {
        modelFetchWorkItem?.cancel()
        modelRequest?.cancel()
        modelRequestID = UUID()
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider.requiresAPIKey, trimmed.count >= 6 else { return }
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.fetchModels(reportMissingKey: false) }
        }
        modelFetchWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: item)
    }

    func commitBaseURL() {
        hasStoredAPIKey = ReleaseInstaller.hasStoredAPIKey(provider: provider, baseURL: baseURL)
    }

    func testConnection() {
        guard let key = effectiveAPIKey(requireForRemote: true) else { return }
        guard !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            activity = .failure(text("请先选择或输入模型。", "Choose or enter a model first."))
            return
        }
        activity = .working(text("正在执行真实生成测试...", "Running a real generation test..."))
        apiClient.testConnection(
            baseURL: baseURL,
            apiKey: key,
            model: model,
            timeout: TimeInterval(timeoutSeconds)
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success:
                    self.activity = .success(self.text("连接成功，模型已返回结果。", "Connected. The model returned a result."))
                case .failure(let error):
                    self.activity = .failure(self.localized(error))
                }
            }
        }
    }

    func save() {
        let storedKey = ReleaseInstaller.storedAPIKey(provider: provider, baseURL: baseURL) ?? ""
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveKey = key.isEmpty ? (provider.requiresAPIKey ? storedKey : "local-openai-compatible") : key
        let configuration: ProviderConfiguration
        do {
            configuration = try ProviderConfiguration(
                provider: provider,
                baseURL: baseURL,
                model: model,
                apiKey: effectiveKey,
                outputLanguage: outputLanguage,
                progressLanguage: progressLanguage,
                timeoutSeconds: timeoutSeconds,
                hotKey: hotKey
            )
        } catch {
            activity = .failure(localized(error))
            return
        }

        activity = .working(text("正在保存并启动服务...", "Saving and starting services..."))
        let setup = SetupConfiguration(
            provider: configuration.provider,
            apiKey: configuration.apiKey,
            baseURL: configuration.baseURL,
            model: configuration.model,
            language: configuration.outputLanguage,
            progressLanguage: configuration.progressLanguage,
            hotKey: configuration.hotKey,
            timeoutSeconds: configuration.timeoutSeconds,
            launchAtLogin: launchAtLogin
        )
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let result = try ReleaseInstaller.install(configuration: setup) { message in
                    DispatchQueue.main.async {
                        self?.activity = .working(self?.localizedProgress(message) ?? message)
                    }
                }
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.apiKey = ""
                    self.hasStoredAPIKey = ReleaseInstaller.hasStoredAPIKey(
                        provider: self.provider,
                        baseURL: self.baseURL
                    )
                    self.hotKey = result.hotKeyDisplayName
                    self.activity = .success(self.text("配置已保存，服务运行正常。", "Saved. Services are healthy."))
                    NotificationCenter.default.post(name: .openPEReloadHotKey, object: nil)
                    self.refreshHealth()
                }
            } catch {
                DispatchQueue.main.async { self?.activity = .failure(self?.localized(error) ?? error.localizedDescription) }
            }
        }
    }

    func restart() {
        activity = .working(text("正在重启服务...", "Restarting services..."))
        NotificationCenter.default.post(name: .openPERestartService, object: nil)
    }

    func setServiceEnabled(_ enabled: Bool) {
        serviceEnabled = enabled
        NotificationCenter.default.post(name: .openPEToggleService, object: enabled)
        activity = .success(enabled
            ? text("快捷键服务已启用。", "Hotkey service enabled.")
            : text("快捷键服务已暂停。", "Hotkey service paused."))
    }

    func repairAccessibility() {
        activity = .working(text("正在重置旧授权...", "Resetting the stale permission..."))
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try ReleaseInstaller.resetAccessibilityPermission()
                DispatchQueue.main.async {
                    ReleaseInstaller.requestAccessibilityPermission()
                    ReleaseInstaller.openAccessibilitySettings()
                    self?.accessibilityTrusted = AXIsProcessTrusted()
                    self?.activity = .notice(self?.text(
                        "旧授权已清除。请在系统设置中重新开启 OpenPE Hotkey，然后返回并点“重启服务”。",
                        "The stale grant was cleared. Enable OpenPE Hotkey again in System Settings, then return and click Restart."
                    ) ?? "Re-enable Accessibility access, then restart the service.")
                }
            } catch {
                DispatchQueue.main.async {
                    self?.activity = .failure(self?.localized(error) ?? error.localizedDescription)
                }
            }
        }
    }

    func refreshHealth() {
        accessibilityTrusted = AXIsProcessTrusted()
        guard let url = URL(string: "http://127.0.0.1:18980/healthz") else { return }
        var request = URLRequest(url: url, timeoutInterval: 2)
        request.httpMethod = "GET"
        URLSession.shared.dataTask(with: request) { [weak self] _, response, _ in
            let healthy = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            DispatchQueue.main.async { self?.serverHealthy = healthy }
        }.resume()
    }

    func text(_ chinese: String, _ english: String) -> String { usesChinese ? chinese : english }

    private func effectiveAPIKey(requireForRemote: Bool) -> String? {
        if !provider.requiresAPIKey { return "" }
        let entered = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !entered.isEmpty { return entered }
        if let stored = ReleaseInstaller.storedAPIKey(provider: provider, baseURL: baseURL),
           !stored.isEmpty { return stored }
        if requireForRemote {
            activity = .failure(text("请输入 API Key。", "Enter an API key."))
        }
        return nil
    }

    private func localized(_ error: Error) -> String {
        if !usesChinese { return error.localizedDescription }
        switch error {
        case ProviderConfigurationError.invalidBaseURL: return "API 地址必须是完整的 HTTP 或 HTTPS URL。"
        case ProviderConfigurationError.modelRequired: return "请选择或输入模型。"
        case ProviderConfigurationError.apiKeyRequired: return "当前供应商需要 API Key。"
        case ProviderConfigurationError.invalidTimeout: return "超时时间必须在 5 到 600 秒之间。"
        case ProviderClientError.invalidURL: return "模型服务地址无效。"
        case ProviderClientError.invalidResponse: return "模型服务返回了无效响应。"
        case ProviderClientError.httpStatus(let status, let message):
            return message.isEmpty ? "模型服务返回 HTTP \(status)。" : "HTTP \(status)：\(message)"
        case ReleaseInstallerError.bundledServerMissing: return "应用包中缺少 openPE 服务端。"
        case ReleaseInstallerError.serverHealthCheckFailed: return "本地模型服务未能通过健康检查。"
        case ReleaseInstallerError.promptEnhancementVerificationFailed:
            return "本地服务已启动，但未能生成优化后的指令。请检查 API 余额、模型名称和接口兼容性。"
        case ReleaseInstallerError.backgroundServicesUnavailable: return "后台服务未能正常启动。"
        default: return error.localizedDescription
        }
    }

    private func localizedProgress(_ message: String) -> String {
        guard usesChinese else { return message }
        switch message {
        case "Saving credentials securely...": return "正在安全保存凭据..."
        case "Writing local configuration...": return "正在写入本地配置..."
        case "Installing the Codex Plugin and Skill...": return "正在安装 Codex 插件与技能..."
        case "Starting background services...": return "正在启动后台服务..."
        case "Starting the local model service...": return "正在启动本地模型服务..."
        case "Verifying prompt enhancement...": return "正在验证指令优化结果..."
        default: return message
        }
    }
}

struct DashboardView: View {
    @ObservedObject var model: DashboardModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    preferenceSection
                    Divider()
                    modelSection
                    Divider()
                    hotKeySection
                    Divider()
                    advancedSection
                }
                .padding(28)
            }
            Divider()
            footer
        }
        .frame(minWidth: 760, minHeight: 600)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: model.apiKey) { _ in model.apiKeyDidChange() }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text("OpenPE Hotkey").font(.title2.weight(.semibold))
                HStack(spacing: 7) {
                    Circle()
                        .fill(
                            model.serverHealthy && model.serviceEnabled && model.accessibilityTrusted && model.hotKeyAvailable
                                ? Color.green
                                : Color.orange
                        )
                        .frame(width: 8, height: 8)
                    Text(statusText).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle(model.text("启用快捷键", "Enable hotkey"), isOn: Binding(
                get: { model.serviceEnabled },
                set: { model.setServiceEnabled($0) }
            ))
            .toggleStyle(.switch)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    private var preferenceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle(model.text("提示词优化", "Prompt enhancement"), systemImage: "wand.and.stars")
                Spacer()
                Text(model.text("智能风格 · 自动保存", "Smart style · Auto-saved")).foregroundStyle(.secondary)
            }
            HStack {
                fieldLabel(model.text("详细程度", "Detail"))
                Picker("Detail", selection: $model.detail) {
                    Text(model.text("简洁", "Concise")).tag(PromptDetail.concise)
                    Text(model.text("均衡", "Balanced")).tag(PromptDetail.balanced)
                    Text(model.text("详细", "Detailed")).tag(PromptDetail.detailed)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 300)
                Spacer()
                Toggle(model.text("附件感知", "Use attachments"), isOn: $model.senseAttachments).toggleStyle(.switch)
            }
            if model.senseAttachments {
                Text(model.text("按快捷键时自动向当前模型发送附件全文或原图。请将文件拖入或粘贴到 Codex 输入框。",
                                "Automatically send complete text or images on hotkey. Drop or paste files into Codex."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var modelSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(model.text("模型服务", "Model service"), systemImage: "cpu")
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                GridRow {
                    fieldLabel(model.text("供应商", "Provider"))
                    Picker("", selection: Binding(
                        get: { model.provider },
                        set: { model.selectProvider($0) }
                    )) {
                        ForEach(ModelProvider.allCases) { provider in
                            Text(provider == .custom
                                ? model.text("自定义", "Custom")
                                : provider.displayName).tag(provider)
                        }
                    }
                    .labelsHidden()
                }
                GridRow {
                    fieldLabel(model.text("API 地址", "API base URL"))
                    TextField("https://…/v1", text: $model.baseURL)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(model.commitBaseURL)
                }
                GridRow {
                    fieldLabel("API Key")
                    SecureField(
                        model.hasStoredAPIKey
                            ? model.text("已安全存储，留空则不修改", "Stored securely; leave blank to keep")
                            : (model.provider.requiresAPIKey ? "sk-..." : model.text("本地服务可留空", "Optional for local servers")),
                        text: $model.apiKey
                    )
                    .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    fieldLabel(model.text("模型", "Model"))
                    HStack(spacing: 8) {
                        TextField(model.text("选择或输入模型名称", "Choose or enter a model"), text: $model.model)
                            .textFieldStyle(.roundedBorder)
                        if !model.modelOptions.isEmpty {
                            Menu {
                                ForEach(model.modelOptions, id: \.self) { name in
                                    Button(name) { model.model = name }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .help(model.text("选择已获取的模型", "Choose a discovered model"))
                        }
                        Button(action: { model.fetchModels() }) { Image(systemName: "arrow.clockwise") }
                            .help(model.text("获取模型列表", "Fetch model list"))
                    }
                }
            }
            HStack {
                Spacer()
                Button(action: model.testConnection) {
                    Label(model.text("测试连接", "Test connection"), systemImage: "bolt.horizontal.circle")
                }
            }
        }
    }

    private var hotKeySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(model.text("快捷键", "Shortcut"), systemImage: "keyboard")
            HStack(spacing: 14) {
                fieldLabel(model.text("全局快捷键", "Global shortcut"))
                ShortcutRecorder(
                    value: $model.hotKey,
                    serviceEnabled: model.serviceEnabled,
                    usesChinese: model.usesChinese
                )
                    .frame(width: 220, height: 32)
                Spacer()
                if !model.accessibilityTrusted {
                    Button(action: model.repairAccessibility) {
                        Label(model.text("修复辅助功能授权", "Repair Accessibility access"), systemImage: "lock.rotation")
                    }
                } else {
                    Label(model.text("辅助功能权限正常", "Accessibility access granted"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var advancedSection: some View {
        DisclosureGroup(isExpanded: $model.showAdvanced) {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                GridRow {
                    fieldLabel(model.text("输出语言", "Output language"))
                    languagePicker(selection: $model.outputLanguage)
                }
                GridRow {
                    fieldLabel(model.text("进度语言", "Progress language"))
                    languagePicker(selection: $model.progressLanguage)
                }
                GridRow {
                    fieldLabel(model.text("超时时间", "Timeout"))
                    HStack {
                        Stepper(value: $model.timeoutSeconds, in: 5...600, step: 5) {
                            Text("\(model.timeoutSeconds) s").monospacedDigit()
                        }
                        Spacer()
                    }
                }
                GridRow {
                    fieldLabel(model.text("登录时启动", "Launch at login"))
                    Toggle("", isOn: $model.launchAtLogin).labelsHidden().toggleStyle(.switch)
                }
            }
            .padding(.top, 14)
        } label: {
            sectionTitle(model.text("高级设置", "Advanced"), systemImage: "slider.horizontal.3")
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            activityView
            Spacer()
            Button(action: model.restart) {
                Label(model.text("重启服务", "Restart"), systemImage: "arrow.counterclockwise")
            }
            Button(action: model.save) {
                Label(model.text("保存配置", "Save"), systemImage: "square.and.arrow.down")
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 15)
    }

    @ViewBuilder private var activityView: some View {
        switch model.activity {
        case .idle:
            EmptyView()
        case .working(let message):
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text(message) }
                .foregroundStyle(.secondary)
        case .success(let message):
            Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .notice(let message):
            Label(message, systemImage: "info.circle.fill").foregroundStyle(.blue)
                .lineLimit(2)
        case .failure(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                .lineLimit(2)
        }
    }

    private var statusText: String {
        if !model.serviceEnabled { return model.text("已暂停", "Paused") }
        if !model.accessibilityTrusted { return model.text("需要辅助功能权限", "Accessibility access needed") }
        if !model.hotKeyAvailable { return model.text("快捷键不可用", "Hotkey unavailable") }
        return model.serverHealthy
            ? model.text("服务运行正常", "Service healthy")
            : model.text("服务未连接", "Service unavailable")
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage).font(.headline)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title).foregroundStyle(.secondary).frame(width: 112, alignment: .trailing)
    }

    private func languagePicker(selection: Binding<String>) -> some View {
        Picker("", selection: selection) {
            Text(model.text("简体中文", "Simplified Chinese")).tag("zh")
            Text("English").tag("en")
        }
        .labelsHidden()
        .frame(width: 180)
    }
}

final class DashboardWindowController: NSWindowController, NSWindowDelegate {
    init(model: DashboardModel) {
        let hosting = NSHostingController(rootView: DashboardView(model: model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "OpenPE Hotkey"
        window.contentViewController = hosting
        window.minSize = NSSize(width: 760, height: 600)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

struct ShortcutRecorder: NSViewRepresentable {
    @Binding var value: String
    let serviceEnabled: Bool
    let usesChinese: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: value, target: context.coordinator, action: #selector(Coordinator.beginRecording))
        button.bezelStyle = .rounded
        context.coordinator.button = button
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.parent = self
        if !context.coordinator.isRecording { button.title = value }
    }

    static func dismantleNSView(_ button: NSButton, coordinator: Coordinator) {
        coordinator.cancelRecording()
    }

    final class Coordinator: NSObject {
        var parent: ShortcutRecorder
        weak var button: NSButton?
        var monitor: Any?
        var isRecording = false
        var shouldResumeService = false
        var windowCloseObserver: NSObjectProtocol?

        init(_ parent: ShortcutRecorder) { self.parent = parent }

        @objc func beginRecording() {
            guard !isRecording else { return }
            isRecording = true
            shouldResumeService = parent.serviceEnabled
            button?.title = parent.usesChinese ? "请按下快捷键" : "Press shortcut"
            if shouldResumeService {
                NotificationCenter.default.post(name: .openPEToggleService, object: false)
            }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.record(event)
                return nil
            }
            if let window = button?.window {
                windowCloseObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.willCloseNotification,
                    object: window,
                    queue: .main
                ) { [weak self] _ in self?.cancelRecording() }
            }
            button?.window?.makeFirstResponder(button)
        }

        private func record(_ event: NSEvent) {
            if event.keyCode == 53 {
                button?.title = parent.value
                finishRecording()
                return
            }
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            var names: [String] = []
            if modifiers.contains(.command) { names.append("Command") }
            if modifiers.contains(.control) { names.append("Control") }
            if modifiers.contains(.option) { names.append("Option") }
            if modifiers.contains(.shift) { names.append("Shift") }
            guard !names.isEmpty, let key = Self.keyName(for: event.keyCode) else {
                NSSound.beep()
                return
            }
            let shortcut = (names + [key]).joined(separator: "+")
            do {
                _ = try HotKeyShortcut(shortcut)
                if Self.hasConflict(keyCode: event.keyCode, modifiers: modifiers) {
                    button?.title = parent.usesChinese ? "快捷键已被占用" : "Shortcut unavailable"
                    NSSound.beep()
                } else {
                    parent.value = shortcut
                    button?.title = shortcut
                }
            } catch {
                button?.title = parent.usesChinese ? "无效快捷键" : "Invalid shortcut"
                NSSound.beep()
            }
            finishRecording()
        }

        private func finishRecording() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            if let windowCloseObserver { NotificationCenter.default.removeObserver(windowCloseObserver) }
            monitor = nil
            windowCloseObserver = nil
            isRecording = false
            if shouldResumeService {
                NotificationCenter.default.post(name: .openPEToggleService, object: true)
            }
            shouldResumeService = false
        }

        func cancelRecording() {
            guard isRecording else { return }
            button?.title = parent.value
            finishRecording()
        }

        private static func hasConflict(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
            var carbonModifiers: UInt32 = 0
            if modifiers.contains(.command) { carbonModifiers |= UInt32(cmdKey) }
            if modifiers.contains(.control) { carbonModifiers |= UInt32(controlKey) }
            if modifiers.contains(.option) { carbonModifiers |= UInt32(optionKey) }
            if modifiers.contains(.shift) { carbonModifiers |= UInt32(shiftKey) }
            var reference: EventHotKeyRef?
            let identifier = EventHotKeyID(signature: OSType(0x4F504552), id: 99)
            let status = RegisterEventHotKey(
                UInt32(keyCode), carbonModifiers, identifier, GetApplicationEventTarget(), 0, &reference
            )
            if let reference { UnregisterEventHotKey(reference) }
            return status != noErr
        }

        private static func keyName(for code: UInt16) -> String? {
            let keys: [UInt16: String] = [
                0:"A", 1:"S", 2:"D", 3:"F", 4:"H", 5:"G", 6:"Z", 7:"X", 8:"C", 9:"V",
                11:"B", 12:"Q", 13:"W", 14:"E", 15:"R", 16:"Y", 17:"T", 18:"1", 19:"2",
                20:"3", 21:"4", 22:"6", 23:"5", 25:"9", 26:"7", 28:"8", 29:"0", 31:"O",
                32:"U", 34:"I", 35:"P", 37:"L", 38:"J", 40:"K", 45:"N", 46:"M",
                122:"F1", 120:"F2", 99:"F3", 118:"F4", 96:"F5", 97:"F6", 98:"F7",
                100:"F8", 101:"F9", 109:"F10", 103:"F11", 111:"F12"
            ]
            return keys[code]
        }
    }
}
