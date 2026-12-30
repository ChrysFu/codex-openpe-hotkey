import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CodexOpenPEHotkeyCore

final class HotKeyController {
    private let configuration: RuntimeConfiguration
    private let client: OpenPEClient
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let feedback = FeedbackPanel()
    private var anchor: CGRect?

    private func present(_ phase: FeedbackPhase) {
        let shortcut = configuration.hotKeyShortcut.displayName
            .replacingOccurrences(of: "Option+", with: "⌥")
            .replacingOccurrences(of: "Command+", with: "⌘")
            .replacingOccurrences(of: "Control+", with: "⌃")
            .replacingOccurrences(of: "Shift+", with: "⇧")
        feedback.present(phase, near: anchor, language: configuration.progressLanguage, shortcut: shortcut)
    }

    private var dismissNotice: DispatchWorkItem?

    private func notice(_ zh: String, _ en: String) {
        dismissNotice?.cancel()
        let message = configuration.progressLanguage == .chinese ? zh : en
        showProgress?(message)
        present(.failed(message))
        let work = DispatchWorkItem { [weak self] in self?.showProgress?("") }
        dismissNotice = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    var showProgress: ((String) -> Void)?
    private var activeSession: ActiveSession? {
        didSet { showProgress?(activeSession.map { progressText(for: $0) } ?? "") }
    }

    init(configuration: RuntimeConfiguration) {
        self.configuration = configuration
        self.client = OpenPEClient(configuration: configuration)
    }

    func start() throws {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let controller = Unmanaged<HotKeyController>
                    .fromOpaque(userData)
                    .takeUnretainedValue()
                controller.handleHotKey()
                return noErr
            },
            1,
            &eventSpec,
            context,
            &eventHandler
        )
        guard handlerStatus == noErr else {
            throw HotKeyError.eventHandlerRegistrationFailed(handlerStatus)
        }

        let hotKeyID = EventHotKeyID(signature: OSType(0x4F504551), id: 1)
        let registrationStatus = RegisterEventHotKey(
            configuration.hotKeyShortcut.carbonKeyCode,
            configuration.hotKeyShortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
        guard registrationStatus == noErr else {
            if let eventHandler {
                RemoveEventHandler(eventHandler)
                self.eventHandler = nil
            }
            throw HotKeyError.hotKeyRegistrationFailed(
                registrationStatus,
                configuration.hotKeyShortcut.displayName
            )
        }
        FileArrival.shared.start()
    }

    func stop() {
        FileArrival.shared.stop()
        dismissNotice?.cancel()
        showProgress?("")
        feedback.hideFeedback()
        activeSession?.cancel()
        activeSession = nil
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
        hotKey = nil
        eventHandler = nil
    }

    private func handleHotKey() {
        Diagnostics.log("hotkey received")
        if let activeSession {
            activeSession.cancel()
            self.activeSession = nil
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == activeSession.slot.processIdentifier {
                present(.cancelled)
            } else {
                feedback.hideFeedback()
            }
            Diagnostics.log("enhancement request cancelled by hotkey")
            return
        }
        guard AXIsProcessTrusted() else {
            notice("请开启辅助功能权限", "Enable Accessibility access")
            Diagnostics.log("accessibility permission unavailable")
            NSSound.beep()
            return
        }
        guard let frontmostApplication = NSWorkspace.shared.frontmostApplication,
              let bundleIdentifier = frontmostApplication.bundleIdentifier,
              configuration.allowedBundleIdentifiers.contains(bundleIdentifier) else {
            Diagnostics.log("frontmost application is not allowed")
            NSSound.beep()
            return
        }

        do {
            anchor = nil
            let slot = try InlineSelectionSlot.capture()
            guard slot.processIdentifier == frontmostApplication.processIdentifier else {
                throw HotKeyError.focusedApplicationMismatch
            }
            anchor = slot.feedbackAnchor
            let textBoundary = try InlineTextBoundary(slot.originalText)
            let session = ActiveSession(slot: slot, textBoundary: textBoundary)
            dismissNotice?.cancel()
            activeSession = session
            guard session.references.count <= 10 else { abort(session, .failed("附件过多 · 最多 10 个")); return }
            if session.references.isEmpty && session.expectedNames.isEmpty { send(session) }
            else { resolveAttachments(session, attempts: 10) }
        } catch {
            if case InlineSelectionError.noSelectedText = error {
                notice("请先选中文字", "Select text first")
            } else if case InlineSelectionError.controlIsNotEditable = error {
                notice("请选中输入框内的文字", "Select text in the input field")
            } else {
                notice("无法确认选区 · 请重新选中文字", "Reselect the text and retry")
            }
            Diagnostics.log("hotkey failed: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    private func stage(_ message: String) {
        showProgress?(message)
        present(.stage(message))
    }

    private func abort(_ session: ActiveSession, _ phase: FeedbackPhase) {
        guard activeSession === session else { return }
        activeSession = nil
        session.cancel()
        present(phase)
    }

    private func resolveAttachments(_ session: ActiveSession, attempts: Int) {
        guard activeSession === session else { return }
        let current = session.slot.attachments
        let known = Set(session.references.map(\.name))
        let names = Set(current.map(\.name))
        let existing = current.filter { known.contains($0.name) }
        guard session.slot.stillSelected, PromptDetail.senseAttachments,
              names.subtracting(known).isSubset(of: session.expectedNames),
              AttachmentReference.canRefresh(session.references, with: existing) else {
            abort(session, .changed)
            return
        }
        guard current.count <= 10 else { abort(session, .failed("附件过多 · 最多 10 个")); return }
        session.references = current
        let urls = current.compactMap(\.url)
        let waiting = session.expectedNames.subtracting(names)
        let absent = waiting.sorted().first.map { AttachmentReference(name: $0, url: nil) }
        guard let missing = current.first(where: { $0.url == nil }) ?? absent else {
            extract(urls, session)
            return
        }
        let ratio = "\(urls.count)/\(current.count + waiting.count)"
        if attempts == 0 || current.filter({ $0.name == missing.name }).count > 1 {
            if !waiting.isEmpty {
                offerFallback(session, urls: [], issue: "附件尚未显示 · \(missing.displayName)")
                return
            }
            let direct = AttachmentLookup(current, indexed: [], transfers: session.transfers)
            if direct.verified {
                extract(direct.urls, session)
                return
            }
            stage("正在用 Spotlight 查找附件 · \(ratio)")
            let unresolved = Set(current.filter { $0.url == nil }.map(\.name))
            session.search.start(names: unresolved) { [weak self, weak session] files in
                guard let self, let session, self.activeSession === session else { return }
                guard session.slot.stillSelected, session.attachmentsMatch else {
                    self.abort(session, .changed); return
                }
                AttachmentSearch.fallback(names: unresolved, indexed: files ?? []) { [weak self, weak session] matches, denied in
                    guard let self, let session, self.activeSession === session else { return }
                    guard session.slot.stillSelected, session.attachmentsMatch else {
                        self.abort(session, .changed); return
                    }
                    let result = AttachmentLookup(current, indexed: matches, transfers: session.transfers)
                    var issue = result.issue
                    if result.urls.isEmpty && denied { issue = "缺少文件夹权限 · 请在隐私与安全性中允许访问" }
                    else if result.urls.isEmpty && files == nil { issue = "索引超时或结果过多 · 请从访达重新粘贴" }
                    self.offerFallback(session, urls: result.urls, issue: issue)
                }
            }
        } else {
            stage("正在匹配附件 \(ratio)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self, weak session] in
                guard let session else { return }
                self?.resolveAttachments(session, attempts: attempts - 1)
            }
        }
    }

    private func offerFallback(_ session: ActiveSession, urls: [URL], issue: String?) {
        feedback.cancelChoice = { [weak self, weak session] in
            if let session { self?.abort(session, .cancelled) }
        }
        feedback.offer(paths: urls, issue: issue, near: anchor) { [weak self, weak session] include in
            guard let self, let session, self.activeSession === session else { return }
            session.timer?.invalidate()
            guard session.slot.stillSelected, session.attachmentsMatch else {
                self.abort(session, .changed); return
            }
            if include && !urls.isEmpty { self.extract(urls, session) }
            else {
                session.textOnly = true
                self.send(session)
            }
        }
        session.timer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self, weak session] timer in
            guard let self, let session, self.activeSession === session else { timer.invalidate(); return }
            if !session.slot.stillSelected || !session.attachmentsMatch || session.elapsed > 90 {
                self.abort(session, .cancelled)
            }
        }
    }

    private func extract(_ urls: [URL], _ session: ActiveSession) {
        stage("已识别 \(urls.count) 个附件")
        DispatchQueue.global(qos: .userInitiated).async { [weak self, weak session] in
            var parts: [AttachmentReader.Part] = []
            var bytes = 0
            var failure: String?
            for (i, url) in urls.enumerated() {
                guard session != nil else { return }
                DispatchQueue.main.async { [weak self, weak session] in
                    guard let self, let session, self.activeSession === session else { return }
                    self.stage("正在读取全文 \(i+1)/\(urls.count)")
                }
                let name = AttachmentReference(name: url.lastPathComponent, url: url).displayName
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let size: Int
                do {
                    size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
                    failure = "\(name) · 文件已移动或删除"; break
                } catch {
                    failure = "\(name) · 请检查文件访问权限"; break
                }
                guard FileManager.default.isReadableFile(atPath: url.path) else {
                    failure = "\(name) · 缺少读取权限"; break
                }
                guard size <= AttachmentReader.maxBytes - bytes else {
                    failure = "\(name) · 附件合计超过 200 MB"; break
                }
                var lastPage = 0
                let part = autoreleasepool {
                    AttachmentReader.load(url) { page, total, scan in
                        lastPage = page
                        guard session != nil else { return false }
                        DispatchQueue.main.async { [weak self, weak session] in
                            guard let self, let session, self.activeSession === session else { return }
                            self.stage("正在\(scan ? "识别" : "解析") PDF · \(page)/\(total) 页")
                        }
                        return true
                    }
                }
                guard let part else {
                    failure = lastPage > 0 ? "\(name) · 第 \(lastPage) 页无法识别" : "\(name) · 请检查格式或加密状态"
                    break
                }
                bytes += size
                parts.append(part)
            }
            let documents = parts
            let reason = failure
            DispatchQueue.main.async { [weak self, weak session] in
                guard let self, let session, self.activeSession === session else { return }
                if let reason {
                    self.abort(session, .failed(reason))
                    return
                }
                self.send(session, documents: documents)
            }
        }
    }

    private func send(_ session: ActiveSession, documents: [AttachmentReader.Part] = []) {
        guard activeSession === session, session.slot.stillSelected, session.attachmentsMatch else {
            abort(session, .changed); return
        }
        let completion: (Result<String, Error>) -> Void = { [weak self, weak session] result in
            DispatchQueue.main.async {
                guard let self, let session, self.activeSession === session else { return }
                self.finish(session: session, result: result)
            }
        }
        do {
            session.startedAt = ProcessInfo.processInfo.systemUptime
            if documents.isEmpty {
                guard let token = ServerTokenStore.string() else { throw HotKeyError.serverTokenUnavailable }
                let prompt = PromptContext(files: []).request(session.textBoundary.requestText,
                                                            detail: session.detail, decision: .textOnly)
                session.task = try client.enhance(prompt: prompt, bearerToken: token, completion: completion)
                present(.running(count: session.count, seconds: 0))
                Diagnostics.log("enhancement request started")
            } else {
                let analysis = AttachmentAnalysis(original: session.textBoundary.requestText, detail: session.detail,
                    progress: { [weak self, weak session] label in
                        guard let self, let session, self.activeSession === session else { return false }
                        guard session.slot.stillSelected, session.attachmentsMatch else {
                            self.abort(session, .changed); return false
                        }
                        session.stage = label
                        self.stage(label)
                        return true
                    }, finish: completion)
                session.analysis = analysis
                analysis.start(documents)
                guard activeSession === session else { return }
            }
            showProgress?(progressText(for: session))
            startProgressTimer(for: session)
        } catch {
            abort(session, .failed("生成失败，请检查模型设置"))
        }
    }

    private func startProgressTimer(for session: ActiveSession) {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self, weak session] _ in
            guard let self, let session, self.activeSession === session else { return }
            self.updateProgress(for: session)
        }
        session.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updateProgress(for session: ActiveSession) {
        guard session.slot.stillSelected, session.attachmentsMatch else {
            session.cancel()
            activeSession = nil
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == session.slot.processIdentifier {
                present(.changed)
            } else {
                feedback.hideFeedback()
            }
            Diagnostics.log("focus or draft changed; enhancement cancelled")
            return
        }
        anchor = session.slot.feedbackAnchor ?? anchor
        if session.references.isEmpty || session.textOnly {
            present(.running(count: session.count, seconds: session.elapsed))
        } else {
            present(.stage("\(session.stage) · \(session.elapsed) 秒"))
        }
        session.frameIndex += 1
        showProgress?(progressText(for: session))
    }

    private func finish(session: ActiveSession, result: Result<String, Error>) {
        session.timer?.invalidate()
        activeSession = nil
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == session.slot.processIdentifier else {
            feedback.hideFeedback()
            return
        }
        guard session.slot.stillSelected, session.attachmentsMatch else {
            present(.changed)
            return
        }
        if case .failure(let error) = result, let refusal = error as? AttachmentRefusal {
            Diagnostics.log("\(session.stage): \(refusal.localizedDescription)")
            session.analysis = nil
            session.startedAt = ProcessInfo.processInfo.systemUptime
            activeSession = session
            let message = "\(session.stage) · 服务商拒绝请求（403）\n\(refusal.guidance)。已保留原文，可仅优化选中文字。"
            offerFallback(session, urls: [], issue: message)
            return
        }
        do {
            let finalPrompt = try session.textBoundary.restoringBoundary(around: result.get())
            guard session.slot.replaceWithFinalText(finalPrompt) else {
                present(.unconfirmed)
                Diagnostics.log("draft changed or paste unconfirmed; no retry")
                NSSound.beep()
                return
            }
            present(.applied)
            Diagnostics.log("enhanced text applied inline")
        } catch {
            switch error {
            case AttachmentClient.Failure.tooLarge:
                notice("模型输入超限 · 请减少附件或更换模型", "Model input limit reached")
            case AttachmentClient.Failure.tooManyBatches:
                notice("附件文字超过 128 批 · 请拆分文件", "Split files into smaller groups")
            case AttachmentClient.Failure.truncated:
                notice("模型输出被截断 · 请调整输出上限", "Model output truncated")
            case AttachmentClient.Failure.unavailable:
                notice("请检查模型地址和密钥访问权限", "Check endpoint and key access")
            case OpenPEClientError.httpError(401, _):
                notice("认证失败 · 请检查密钥或重启服务", "Authentication failed")
            case OpenPEClientError.httpError(let status, _):
                notice("生成失败 · HTTP \(status)", "HTTP \(status)")
            default:
                notice("生成失败 · 检查服务", "Check OpenPE service")
            }
            Diagnostics.log("enhancement request failed: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    private func progressText(for session: ActiveSession) -> String {
        let elapsed = session.elapsed
        return ProgressIndicator(
            elapsedSeconds: elapsed,
            frameIndex: session.frameIndex,
            language: configuration.progressLanguage
        ).text
    }
}

private final class ActiveSession {
    let slot: InlineSelectionSlot
    let textBoundary: InlineTextBoundary
    let detail = PromptDetail.current
    let transfers: [URL]
    let search = AttachmentSearch()
    var textOnly = false
    let expectedNames: Set<String>
    var references: [AttachmentReference]
    let sensing = PromptDetail.senseAttachments
    var attachmentsMatch: Bool { !sensing || (PromptDetail.senseAttachments && slot.attachments == references) }
    var startedAt = ProcessInfo.processInfo.systemUptime
    var elapsed: Int { Int(ProcessInfo.processInfo.systemUptime - startedAt) }
    let count: Int
    var frameIndex = 0
    var timer: Timer?
    var stage = "正在优化"
    var analysis: AttachmentAnalysis?
    var task: URLSessionDataTask?

    init(
        slot: InlineSelectionSlot,
        textBoundary: InlineTextBoundary
    ) {
        self.transfers = sensing ? slot.recentFiles : []
        self.expectedNames = sensing ? slot.arrivingNames : []
        self.references = sensing ? slot.attachments : []
        self.count = slot.originalText.count
        self.slot = slot
        self.textBoundary = textBoundary
    }

    func cancel() {
        timer?.invalidate()
        search.cancel()
        analysis?.cancel()
        task?.cancel()
    }
}

enum HotKeyError: LocalizedError {
    case eventHandlerRegistrationFailed(OSStatus)
    case hotKeyRegistrationFailed(OSStatus, String)
    case focusedApplicationMismatch
    case serverTokenUnavailable

    var errorDescription: String? {
        switch self {
        case .eventHandlerRegistrationFailed(let status):
            return "Could not register the keyboard event handler (OSStatus \(status))"
        case .hotKeyRegistrationFailed(let status, let shortcut):
            return "Could not register \(shortcut) (OSStatus \(status))"
        case .focusedApplicationMismatch:
            return "Focused text control does not belong to the frontmost application"
        case .serverTokenUnavailable:
            return "OpenPE server token is missing from Keychain"
        }
    }
}

private extension HotKeyShortcut {
    var carbonModifiers: UInt32 {
        modifiers.reduce(UInt32(0)) { result, modifier in
            switch modifier {
            case .command: return result | UInt32(cmdKey)
            case .control: return result | UInt32(controlKey)
            case .option: return result | UInt32(optionKey)
            case .shift: return result | UInt32(shiftKey)
            }
        }
    }

    var carbonKeyCode: UInt32 {
        let keyCodes: [String: Int] = [
            "A": kVK_ANSI_A, "B": kVK_ANSI_B, "C": kVK_ANSI_C,
            "D": kVK_ANSI_D, "E": kVK_ANSI_E, "F": kVK_ANSI_F,
            "G": kVK_ANSI_G, "H": kVK_ANSI_H, "I": kVK_ANSI_I,
            "J": kVK_ANSI_J, "K": kVK_ANSI_K, "L": kVK_ANSI_L,
            "M": kVK_ANSI_M, "N": kVK_ANSI_N, "O": kVK_ANSI_O,
            "P": kVK_ANSI_P, "Q": kVK_ANSI_Q, "R": kVK_ANSI_R,
            "S": kVK_ANSI_S, "T": kVK_ANSI_T, "U": kVK_ANSI_U,
            "V": kVK_ANSI_V, "W": kVK_ANSI_W, "X": kVK_ANSI_X,
            "Y": kVK_ANSI_Y, "Z": kVK_ANSI_Z,
            "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2,
            "3": kVK_ANSI_3, "4": kVK_ANSI_4, "5": kVK_ANSI_5,
            "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8,
            "9": kVK_ANSI_9,
            "F1": kVK_F1, "F2": kVK_F2, "F3": kVK_F3, "F4": kVK_F4,
            "F5": kVK_F5, "F6": kVK_F6, "F7": kVK_F7, "F8": kVK_F8,
            "F9": kVK_F9, "F10": kVK_F10, "F11": kVK_F11, "F12": kVK_F12
        ]
        return UInt32(keyCodes[key]!)
    }
}
