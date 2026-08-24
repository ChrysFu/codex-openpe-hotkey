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

public struct UndoableTextReplacement: Equatable {
    public let undoBaselineDocument: String
    public let finalDocument: String

    public init(
        document: String,
        range: NSRange,
        displayedText: String,
        originalText: String,
        finalText: String
    ) throws {
        let document = document as NSString
        guard range.location >= 0,
              range.length >= 0,
              NSMaxRange(range) <= document.length,
              document.substring(with: range) == displayedText else {
            throw InlineTextReplacementError.selectionChanged
        }

        undoBaselineDocument = document.replacingCharacters(in: range, with: originalText)
        let finalRange = NSRange(location: range.location, length: (originalText as NSString).length)
        finalDocument = (undoBaselineDocument as NSString).replacingCharacters(in: finalRange, with: finalText)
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
