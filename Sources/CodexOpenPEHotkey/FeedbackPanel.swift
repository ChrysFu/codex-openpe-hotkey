import AppKit
import CodexOpenPEHotkeyCore

final class FeedbackPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private let spinner = NSProgressIndicator()
    private let symbol = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let hint = NSTextField(labelWithString: "")
    private let actions = NSStackView()
    private var decision: ((Bool) -> Void)?
    private var dismissal: DispatchWorkItem?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isReleasedWhenClosed = false
        let surface = NSVisualEffectView()
        surface.material = .popover
        surface.state = .active
        surface.wantsLayer = true
        surface.layer?.cornerRadius = 13
        surface.layer?.masksToBounds = true
        contentView = surface
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        hint.font = .systemFont(ofSize: 12, weight: .medium)
        hint.textColor = .secondaryLabelColor
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        actions.orientation = .vertical
        actions.alignment = .leading
        actions.spacing = 8
        actions.isHidden = true
        for view in [spinner, symbol, label, hint, actions] { surface.addSubview(view) }
    }

    func present(_ phase: FeedbackPhase, near anchor: CGRect?, language: ProgressLanguage, shortcut: String) {
        cancelChoice = nil
        decision = nil
        actions.isHidden = true
        ignoresMouseEvents = true
        dismissal?.cancel()
        label.isHidden = false
        label.stringValue = phase.label(language)
        label.sizeToFit()
        hint.stringValue = language == .chinese ? "\(shortcut) 取消" : "\(shortcut) Cancel"
        hint.sizeToFit()
        hint.isHidden = !phase.isBusy
        symbol.isHidden = phase.isBusy
        if phase.isBusy {
            spinner.startAnimation(nil)
        } else {
            spinner.stopAnimation(nil)
            let icon: String
            switch phase {
            case .applied: icon = "checkmark.circle.fill"; symbol.contentTintColor = .systemGreen
            case .cancelled, .changed: icon = "stop.circle.fill"; symbol.contentTintColor = .secondaryLabelColor
            default: icon = "exclamationmark.triangle.fill"; symbol.contentTintColor = .systemOrange
            }
            symbol.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
        }
        let width = phase.isBusy ? max(158, label.frame.width + 10) : label.frame.width
        let size = CGSize(width: 52 + width + (phase.isBusy ? hint.frame.width : 0), height: 40)
        let target = anchor ?? CGRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 1))
        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: target.midX, y: target.midY)) } ?? NSScreen.main
        guard let screen else { return }
        setFrame(FeedbackPlacement.frame(anchor: target, visible: screen.visibleFrame, size: size), display: true)
        spinner.frame = CGRect(x: 13, y: 12, width: 16, height: 16)
        symbol.frame = spinner.frame
        label.setFrameOrigin(NSPoint(x: 36, y: floor((40 - label.frame.height) / 2)))
        hint.setFrameOrigin(NSPoint(x: 36 + width, y: floor((40 - hint.frame.height) / 2)))
        orderFrontRegardless()
        if !phase.isBusy {
            let work = DispatchWorkItem { [weak self] in self?.hideFeedback() }
            dismissal = work
            let duration: Double
            switch phase {
            case .failed: duration = 5
            case .applied: duration = 1.5
            default: duration = 2.5
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
        }
    }

    // Buttons live in the non-activating panel so the original editor stays focused.
    func offer(paths: [URL], issue: String?, near anchor: CGRect?, choose: @escaping (Bool) -> Void) {
        dismissal?.cancel()
        spinner.stopAnimation(nil)
        [symbol, label, hint].forEach { $0.isHidden = true }
        actions.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let screen else { cancelChoice?(); return }
        let width = min(540, screen.visibleFrame.width - 60)
        func line(_ text: String, bold: Bool = false) {
            let field = NSTextField(wrappingLabelWithString: text)
            field.font = bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 12)
            field.preferredMaxLayoutWidth = width
            field.widthAnchor.constraint(equalToConstant: width).isActive = true
            field.lineBreakMode = .byCharWrapping
            actions.addArrangedSubview(field)
        }
        line(issue ?? "找到同名文件 · 请核对发送给模型的文件", bold: true)
        for url in paths { line(url.path) }
        let buttons = NSStackView()
        func button(_ title: String, _ selector: Selector) {
            buttons.addArrangedSubview(NSButton(title: title, target: self, action: selector))
        }
        if !paths.isEmpty { button("使用这些文件", #selector(includeFiles)) }
        button("仅优化文字", #selector(textOnly))
        button("取消", #selector(dismissChoice))
        actions.addArrangedSubview(buttons)
        actions.isHidden = false
        let size = actions.fittingSize
        if size.height > screen.visibleFrame.height - 60 && !paths.isEmpty {
            offer(paths: [], issue: "路径过长 · 请从访达重新粘贴", near: anchor, choose: choose)
            return
        }
        let target = anchor ?? CGRect(origin: NSEvent.mouseLocation, size: .zero)
        setFrame(FeedbackPlacement.frame(anchor: target, visible: screen.visibleFrame,
                                        size: CGSize(width: width + 32, height: size.height + 28)), display: true)
        actions.frame = CGRect(origin: CGPoint(x: 16, y: 14), size: size)
        decision = choose
        ignoresMouseEvents = false
        orderFrontRegardless()
    }

    @objc private func includeFiles() { decision?(true) }
    @objc private func textOnly() { decision?(false) }
    var cancelChoice: (() -> Void)?
    @objc private func dismissChoice() { cancelChoice?() }

    func hideFeedback() {
        cancelChoice = nil
        decision = nil
        actions.isHidden = true
        ignoresMouseEvents = true
        dismissal?.cancel()
        dismissal = nil
        spinner.stopAnimation(nil)
        orderOut(nil)
    }
}
