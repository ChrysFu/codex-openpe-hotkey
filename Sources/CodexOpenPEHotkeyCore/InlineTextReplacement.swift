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

    public init(document: String, range: NSRange, selected: String) throws {
        guard range.location >= 0, range.length > 0,
              range.location <= document.utf16.count - range.length,
              (document as NSString).substring(with: range).utf16.elementsEqual(selected.utf16) else {
            throw InlineTextReplacementError.selectionChanged
        }
        self.document = document
        self.range = range
    }

    public func matches(document: String, range: NSRange) -> Bool {
        self.range == range && self.document.utf16.elementsEqual(document.utf16)
    }

    public func replacing(with text: String) -> String {
        (document as NSString).replacingCharacters(in: range, with: text)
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
