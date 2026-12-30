import CodexOpenPEHotkeyCore
import Foundation
import PDFKit
import Vision
import UniformTypeIdentifiers
import ImageIO

enum AttachmentReader {
    static let maxBytes = 200_000_000
    static let xmlLimit = 25_000_000
    enum Part {
        case text(AttachmentDocument)
        case image(String, String)
    }
    static func load(_ url: URL, progress: (Int, Int, Bool) -> Bool = { _,_,_ in true }) -> Part? {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost" else { return nil }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              info.isRegularFile == true, info.isSymbolicLink != true,
              let size = info.fileSize, size > 0, size <= maxBytes else { return nil }
        if let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) {
            guard let mime = type.preferredMIMEType,
                  ["image/png","image/jpeg","image/webp","image/gif"].contains(mime),
                  let bytes = try? Data(contentsOf: url), bytes.count == size,
                  CGImageSourceCreateWithData(bytes as CFData, nil) != nil else { return nil }
            return .image(url.lastPathComponent, "data:\(mime);base64," + bytes.base64EncodedString())
        }
        return read(url, progress: progress).map(Part.text)
    }
    static func read(_ url: URL, progress: (Int, Int, Bool) -> Bool) -> AttachmentDocument? {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost",
              let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              info.isRegularFile == true, info.isSymbolicLink != true,
              let bytes = info.fileSize, bytes <= maxBytes else { return nil }
        let ext = url.pathExtension.lowercased()
        var text = ""
        switch ext {
        case "pdf":
            guard let pdf = PDFDocument(url: url), !pdf.isLocked else { return nil }
            var total = 0
            for i in 0..<pdf.pageCount {
                let content: String? = autoreleasepool {
                    guard let page = pdf.page(at: i) else { return nil }
                    let embedded = page.string ?? ""
                    let scan = embedded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    guard progress(i + 1, pdf.pageCount, scan) else { return nil }
                    return scan ? recognize(page) : embedded
                }
                guard let content, !content.isEmpty else { return nil }
                let section = "【第 \(i + 1) 页】\n" + content + "\n"
                total += section.utf8.count
                guard total <= maxBytes else { return nil }
                text += section
            }
        case "docx", "xlsx", "pptx":
            text = OfficeText.extract(url, ext)
        default:
            guard let data = try? Data(contentsOf: url), data.count == bytes, !data.contains(0),
                  let decoded = String(data: data, encoding: .utf8) else { return nil }
            text = decoded
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return AttachmentDocument(name: url.lastPathComponent, text: text)
    }
    private static func recognize(_ page: PDFPage) -> String? {
        let size = page.bounds(for: .cropBox).size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = 2000 / max(size.width, size.height)
        let image = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .cropBox)
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        do {
            try VNImageRequestHandler(cgImage: cg).perform([request])
            return request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        } catch { return nil }
    }

}

// Read named XML members only, without extracting files on disk.
private final class OfficeText: NSObject, XMLParserDelegate {
    private var output = ""
    private var strings = [String]()
    private var shared = false
    private var reading = false
    private var value = ""
    private var collecting = false
    private var entry = ""

    static func extract(_ url: URL, _ ext: String) -> String {
        let reader = OfficeText()
        guard let listing = memberData(url, nil), let names = String(data: listing, encoding: .utf8) else { return "" }
        let entries = names.components(separatedBy: .newlines)
        let pattern: String
        switch ext {
        case "docx": pattern = #"^word/(document|header[0-9]+|footer[0-9]+|endnotes|footnotes|comments)\.xml$"#
        case "xlsx":
            if entries.contains("xl/sharedStrings.xml") {
                reader.collecting = true
                guard reader.parse(url, "xl/sharedStrings.xml") else { return "" }
                reader.collecting = false
            }
            pattern = #"^xl/worksheets/sheet[0-9]+\.xml$"#
        default: pattern = #"^ppt/(slides/slide|notesSlides/notesSlide)[0-9]+\.xml$"#
        }
        let members = entries.filter { $0.range(of: pattern, options: .regularExpression) != nil }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        guard members.count <= 500 else { return "" }
        for member in members {
            guard reader.parse(url, member) else { return "" }
            reader.output += "\n"
        }
        return reader.output
    }

    private static func memberData(_ url: URL, _ name: String?) -> Data? {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        task.arguments = name.map { ["-p", url.path, $0] } ?? ["-Z1", url.path]
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        let file = pipe.fileHandleForReading
        defer { try? file.close() }
        var data = Data()
        while let chunk = try? file.read(upToCount: 32768), !chunk.isEmpty {
            data.append(chunk)
            if data.count > AttachmentReader.xmlLimit { task.terminate(); return nil }
        }
        task.waitUntilExit()
        return task.terminationStatus == 0 ? data : nil
    }

    private var remaining = AttachmentReader.xmlLimit
    private func parse(_ url: URL, _ member: String) -> Bool {
        guard let data = Self.memberData(url,member), !data.isEmpty, data.count <= remaining,
              data.range(of: Data("<!DOCTYPE".utf8)) == nil else { return false }
        remaining -= data.count
        let xml = XMLParser(data: data)
        xml.shouldResolveExternalEntities = false
        xml.delegate = self
        return xml.parse()
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        if name == "c" { shared = attributes["t"] == "s" }
        if name == "si" { entry = "" }
        if ["w:t","a:t","t","v"].contains(name) { reading = true; value = "" }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if reading { value += string }
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "si" { strings.append(entry) }
        if ["w:p","a:p","row"].contains(name) { output += "\n" }
        if ["w:t","a:t","t","v"].contains(name) {
            reading = false
            if collecting { entry += value }
            else if shared && name == "v" {
                if let i = Int(value), strings.indices.contains(i) { output += strings[i] + "\t" }
            } else { output += value + (name == "v" || name == "t" ? "\t" : "") }
        }

    }
}
