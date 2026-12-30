import Foundation

// No index content or user permission required. A single-child OR crashes
// NSMetadataQuery at setup time, even before any results arrive.
@main
struct SpotlightCheck {
    static func main() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let sample = folder.appendingPathComponent("★示例.pdf")
        try! Data([1]).write(to: sample)
        let found = AttachmentSearch.localMatches(names: ["★示例.pdf", "../other.pdf"], folders: [folder])
        precondition(found.files == [sample] && !found.denied)
        for count in [1, 4, 10] {
            let search = AttachmentSearch()
            let names = Set((0..<count).map { "OpenPE-\(UUID().uuidString)-\($0).pdf" })
            search.start(names: names) { _ in }
            search.cancel()
        }
        print("Spotlight query setup and cancellation passed")
    }
}
