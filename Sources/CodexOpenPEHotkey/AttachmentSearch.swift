import Foundation

// Run on the main run loop. Spotlight gathers metadata asynchronously.
final class AttachmentSearch {
    private let query = NSMetadataQuery()
    private var observer: NSObjectProtocol?
    private var deadline: DispatchWorkItem?

    static func localMatches(names: Set<String>, folders: [URL]) -> (files: [URL], denied: Bool) {
        var files: [URL] = []
        var denied = false
        for folder in folders {
            for name in names where !name.hasPrefix(".") && !name.contains("/") && !name.isEmpty {
                let url = folder.appendingPathComponent(name, isDirectory: false)
                do {
                    let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .nameKey])
                    if info.isRegularFile == true, info.isSymbolicLink != true, info.name == name {
                        files.append(url)
                    }
                } catch let error as CocoaError where error.code == .fileReadNoPermission {
                    denied = true
                } catch { continue }
            }
        }
        return (files, denied)
    }

    static func fallback(names: Set<String>, indexed: [URL], completion: @escaping ([URL], Bool) -> Void) {
        let missing = names.subtracting(indexed.map(\.lastPathComponent))
        guard !missing.isEmpty else { completion(indexed, false); return }
        DispatchQueue.global(qos: .userInitiated).async {
            let directories: [FileManager.SearchPathDirectory] = [.downloadsDirectory, .desktopDirectory, .documentDirectory]
            let folders = directories.compactMap { FileManager.default.urls(for: $0, in: .userDomainMask).first }
            let result = localMatches(names: missing, folders: folders)
            DispatchQueue.main.async { completion(indexed + result.files, result.denied) }
        }
    }

    func start(names: Set<String>, completion: @escaping ([URL]?) -> Void) {
        guard !names.isEmpty else { completion([]); return }
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        // NSMetadataQuery raises an Objective-C exception for a one-child OR.
        let filters = names.map { NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, $0) }
        query.predicate = filters.count == 1 ? filters[0] : NSCompoundPredicate(orPredicateWithSubpredicates: filters)
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering,
                                                         object: query, queue: .main) { [weak self] _ in
            guard let self, self.observer != nil else { return }
            self.query.disableUpdates()
            var files: [URL] = []
            if self.query.resultCount <= 200 {
                for index in 0..<self.query.resultCount {
                    guard let item = self.query.result(at: index) as? NSMetadataItem,
                          let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { continue }
                    let url = URL(fileURLWithPath: path, isDirectory: false)
                    guard
                          url.isFileURL, names.contains(url.lastPathComponent),
                          !url.pathComponents.contains(where: { $0.hasPrefix(".") }) else { continue }
                    files.append(url)
                }
            }
            let overflow = self.query.resultCount > 200
            self.cancel()
            completion(overflow ? nil : files)
        }
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, self.observer != nil else { return }
            self.cancel()
            completion(nil)
        }
        deadline = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: timeout)
        if !query.start() { cancel(); completion(nil) }
    }

    func cancel() {
        deadline?.cancel()
        deadline = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        if query.isStarted { query.stop() }
    }
    deinit { cancel() }
}
