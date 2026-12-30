import Foundation

public enum AttachmentBatch {
    public static let bytes = 24_000

    public static func split(_ text: String) -> [String] {
        var chunks = [String]()
        var chunk = ""
        var size = 0
        for scalar in text.unicodeScalars {
            let length = scalar.utf8.count
            if size + length > bytes {
                chunks.append(chunk)
                chunk = ""
                size = 0
            }
            chunk.unicodeScalars.append(scalar)
            size += length
        }
        if !chunk.isEmpty { chunks.append(chunk) }
        return chunks
    }
}
