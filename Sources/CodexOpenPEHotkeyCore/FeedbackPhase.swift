import CoreGraphics

public enum FeedbackPhase: Equatable {
    case stage(String)
    case running(count: Int, seconds: Int)
    case cancelled, applied, changed, unconfirmed
    case failed(String)

    public var isBusy: Bool {
        if case .stage = self { return true }
        if case .running = self { return true }
        return false
    }

    public func label(_ language: ProgressLanguage) -> String {
        let zh = language == .chinese
        switch self {
        case .stage(let label): return label
        case .running(let count, 0):
            return zh ? "已读取 \(count) 字" : "Read \(count) characters"
        case .running(_, let seconds):
            return zh ? "正在优化 · \(seconds) 秒" : "Optimizing · \(seconds)s"
        case .cancelled: return zh ? "已取消，原文已保留" : "Cancelled · Original kept"
        case .applied: return zh ? "已回填" : "Applied"
        case .changed: return zh ? "选区已变化，已停止优化" : "Selection changed · Stopped"
        case .unconfirmed: return zh ? "请检查回填结果" : "Check the pasted text"
        case .failed(let message): return message
        }
    }
}

public enum FeedbackPlacement {
    public static func frame(anchor: CGRect, visible: CGRect, size: CGSize) -> CGRect {
        let safe = visible.insetBy(dx: 8, dy: 8)
        let above = anchor.maxY + 9
        let y = above + size.height <= safe.maxY ? above : anchor.minY - size.height - 9
        return CGRect(x: max(safe.minX, min(anchor.midX - size.width / 2, safe.maxX - size.width)),
                      y: max(safe.minY, min(y, safe.maxY - size.height)),
                      width: size.width, height: size.height).integral
    }
}
