import AppKit
import CodexOpenPEHotkeyCore

@main
struct FeedbackCheck {
    @MainActor static func main() {
        _ = NSApplication.shared
        let panel = FeedbackPanel()
        let path = URL(fileURLWithPath: "/tmp/sample.pdf")
        panel.offer(paths: [path], issue: nil, near: nil) { _ in }
        defer { panel.hideFeedback() }
        for phase in [FeedbackPhase.stage("正在分析附件 1/2"), .failed("HTTP 403"), .applied] {
            panel.present(phase, near: nil, language: .chinese, shortcut: "⌥Q")
            let labels = panel.contentView!.subviews.compactMap { $0 as? NSTextField }
            guard labels.contains(where: { !$0.isHidden && $0.stringValue == phase.label(.chinese) && $0.frame.width > 0 }) else {
                print("Missing visible feedback after file confirmation: \(phase)")
                exit(1)
            }
        }
        print("Attachment feedback visible after confirmation")
    }
}
