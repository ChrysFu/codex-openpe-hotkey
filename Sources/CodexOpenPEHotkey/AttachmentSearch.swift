import Foundation

// Run on the main run loop. Spotlight gathers metadata asynchronously.
final class AttachmentSearch {
    private let query = NSMetadataQuery()
    private var observer: NSObjectProtocol?
    private var deadline: DispatchWorkItem?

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
