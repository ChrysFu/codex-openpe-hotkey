import Foundation

public struct InlineTextBoundary: Equatable {
    public let requestText: String

    private let leadingWhitespace: String
    private let trailingWhitespace: String

    public init(_ selectedText: String) throws {
        requestText = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !requestText.isEmpty else { throw InlineTextReplacementError.emptyText }

        leadingWhitespace = String(selectedText.prefix(while: { $0.isWhitespace }))
        let withoutLeading = selectedText.dropFirst(leadingWhitespace.count)
        trailingWhitespace = String(withoutLeading.reversed().prefix(while: { $0.isWhitespace }).reversed())
    }

    public func restoringBoundary(around enhancedText: String) throws -> String {
        let normalized = enhancedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { throw InlineTextReplacementError.emptyText }
        return leadingWhitespace + normalized + trailingWhitespace
    }
}

// Local snapshot only. The network client receives just the selected text.
public struct DraftSelection {
    private let document: String
    private let range: NSRange
    private let replacementRange: NSRange

    // AXValue and AXSelectedText may use different line and space separators.
    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n")
            .replacingOccurrences(of: "\u{00a0}", with: " ")
    }

    public init(document: String, range: NSRange, selected: String) throws {
        guard range.location >= 0, range.length > 0,
              range.location <= Int.max - range.length else {
            throw InlineTextReplacementError.selectionChanged
        }
        self.document = document
        self.range = range
        let expected = Self.plain(selected)
        func agrees(_ candidate: NSRange) -> Bool {
            guard NSMaxRange(candidate) <= document.utf16.count,
                  let indices = Range(candidate, in: document) else { return false }
            return Self.plain(String(document[indices])).utf16.elementsEqual(expected.utf16)
        }
        if agrees(range) {
            replacementRange = range
            return
        }

        // Translate CRLF ↔ LF offsets only. Never search for matching text
        // elsewhere, or accept an endpoint inside a line break.
        let width = selected.contains("\r\n") ? 2 : 1
        let units = document as NSString
        var raw = 0
        var reported = 0
        var start: Int?
        while raw < units.length && reported < NSMaxRange(range) {
            if reported == range.location { start = raw }
            let unit = units.character(at: raw)
            if unit == 13 && raw + 1 < units.length && units.character(at: raw + 1) == 10 {
                raw += 2
                reported += width
            } else {
                raw += 1
                reported += unit == 10 ? width : 1
            }
        }
        guard let start, reported == NSMaxRange(range) else { throw InlineTextReplacementError.selectionChanged }
        let mapped = NSRange(location: start, length: raw - start)
        guard agrees(mapped) else { throw InlineTextReplacementError.selectionChanged }
        replacementRange = mapped
    }

    public func pasteVerifier(for replacement: String) -> (String) -> Bool {
        let expected = Self.plain(replacing(with: replacement))
        return { Self.plain($0).utf16.elementsEqual(expected.utf16) }
    }

    public func matches(document: String, range: NSRange) -> Bool {
        self.range == range && self.document.utf16.elementsEqual(document.utf16)
    }

    public func replacing(with text: String) -> String {
        (document as NSString).replacingCharacters(in: replacementRange, with: text)
    }
}

public enum InlineTextReplacementError: LocalizedError, Equatable {
    case emptyText
    case selectionChanged

    public var errorDescription: String? {
        switch self {
        case .emptyText:
            return "Prompt text must not be empty"
        case .selectionChanged:
            return "The selected prompt changed before replacement"
        }
    }
}
