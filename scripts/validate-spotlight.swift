import Foundation

// No index content or user permission required. A single-child OR crashes
// NSMetadataQuery at setup time, even before any results arrive.
@main
struct SpotlightCheck {
    static func main() {
        for count in [1, 4, 10] {
            let search = AttachmentSearch()
            let names = Set((0..<count).map { "OpenPE-\(UUID().uuidString)-\($0).pdf" })
            search.start(names: names) { _ in }
            search.cancel()
        }
        print("Spotlight query setup and cancellation passed")
    }
}
