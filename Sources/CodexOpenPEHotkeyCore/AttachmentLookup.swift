import Foundation

public struct AttachmentLookup {
    public private(set) var urls: [URL] = []
    public private(set) var verified = false
    public private(set) var issue: String?

    public init(_ cards: [AttachmentReference], indexed: [URL], transfers: [URL]) {
        var result: [URL] = []
        var trusted = true
        for card in cards {
            guard cards.filter({ $0.name == card.name }).count == 1 else {
                issue = "同名附件 · \(card.displayName)"
                return
            }
            if let url = card.url { result.append(url); continue }
            let sources = Set(transfers.filter { $0.isFileURL && $0.lastPathComponent == card.name })
            if sources.count == 1, let source = sources.first {
                result.append(source)
                continue
            }
            trusted = false
            let hits = Set(indexed.filter { $0.isFileURL && $0.lastPathComponent == card.name })
            guard hits.count == 1, sources.isEmpty, let file = hits.first else {
                issue = (hits.isEmpty && sources.isEmpty ? "未找到 · " : "多个来源 · ") + card.displayName
                return
            }
            result.append(file)
        }
        urls = result
        verified = trusted && !result.isEmpty
    }
}
