import AppKit
import ApplicationServices
import CodexOpenPEHotkeyCore

// Keep transfer evidence scoped to the receiving composer, even if its chips are rebuilt.
final class FileArrival {
    static let shared = FileArrival()
    private struct Link {
        let chip: AXUIElement
        let url: URL
        let expires: Date
    }
    private var links: [Link] = []
    private var arrivals: [(composer: AXUIElement, url: URL, received: Date)] = []

    func recentFiles(in composer: AXUIElement, pendingOnly: Bool = false) -> [URL] {
        arrivals.removeAll { Date().timeIntervalSince($0.received) > 12 }
        return arrivals.filter { CFEqual($0.composer, composer) && (!pendingOnly || Date().timeIntervalSince($0.received) < 4) }.map(\.url)
    }

    private var monitor: Any?
    private var drag: (pid: pid_t, urls: [URL], before: [InlineSelectionSlot.Chip], time: Date)?
    private var lastRead = Date.distantPast

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.observe(event)
        }
    }
    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        arrivals.removeAll()
        links.removeAll()
        drag = nil
    }
    func url(for chip: AXUIElement, name: String) -> URL? {
        links.removeAll { $0.expires < Date() }
        return links.last { CFEqual($0.chip, chip) && $0.url.lastPathComponent == name }?.url
    }

    private func files(_ board: NSPasteboard) -> [URL] {
        guard board.types?.contains(.fileURL) == true else { return [] }
        return board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly:true]) as? [URL] ?? []
    }

    private func observe(_ event: NSEvent) {
        guard PromptDetail.senseAttachments else { drag = nil; links.removeAll(); arrivals.removeAll(); return }
        if event.type == .keyDown {
            guard event.keyCode == 9, event.modifierFlags.intersection([.command,.control,.shift,.option]) == .command,
                  let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == "com.openai.codex",
                  let before = InlineSelectionSlot.focusedChips(app.processIdentifier) else { return }
            let urls = files(.general)
            if !urls.isEmpty { associate(urls, with: app.processIdentifier, excluding: before) }
        } else if event.type == .leftMouseDragged {
            guard Date().timeIntervalSince(lastRead) > 0.12 else { return }
            lastRead = Date()
            guard let pid = codexAtPointer() else { drag = nil; return }
            let urls = files(NSPasteboard(name: .drag))
            guard !urls.isEmpty else { drag = nil; return }
            let before = drag?.urls == urls ? drag!.before : (InlineSelectionSlot.focusedChips(pid) ?? [])
            drag = (pid, urls, before, Date())
        } else {
            defer { drag = nil }
            guard let drag, Date().timeIntervalSince(drag.time) < 3, codexAtPointer() == drag.pid else { return }
            associate(drag.urls, with: drag.pid, excluding: drag.before)
        }
    }

    private func codexAtPointer() -> pid_t? {
        guard let point = CGEvent(source: nil)?.location,
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").first else { return nil }
        var node: AXUIElement?
        var pid: pid_t = 0
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &node) == .success,
              let node, AXUIElementGetPid(node, &pid) == .success, pid == app.processIdentifier else { return nil }
        return pid
    }

    private func associate(_ urls: [URL], with pid: pid_t, excluding old: [InlineSelectionSlot.Chip]) {
        let composer = InlineSelectionSlot.focusedEditableElement(for: pid)
        let byName = Dictionary(grouping: urls, by: \.lastPathComponent)
        var pending = urls.filter { url in
            url.isFileURL && byName[url.lastPathComponent]?.count == 1 &&
                !old.contains(where: { $0.reference.name == url.lastPathComponent })
        }
        if let composer {
            arrivals.removeAll { Date().timeIntervalSince($0.received) > 12 }
            for url in pending.prefix(11) {
                arrivals.append((composer, url, Date()))
            }
        }
        for delay in [0.08, 0.25, 0.55, 1.3, 2.4, 3.7] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.monitor != nil, PromptDetail.senseAttachments, !pending.isEmpty,
                      let active = InlineSelectionSlot.focusedEditableElement(for: pid),
                      composer.map({ CFEqual(active, $0) }) ?? true,
                      let chips = InlineSelectionSlot.focusedChips(pid) else { return }
                for url in pending {
                    let matches = chips.filter { $0.reference.name == url.lastPathComponent }
                    guard matches.count == 1, let match = matches.first, match.reference.url == nil,
                          !old.contains(where: { CFEqual($0.control, match.control) }) else { continue }
                    pending.removeAll { $0 == url }
                    self.links.append(Link(chip: match.control, url: url, expires: Date().addingTimeInterval(3600)))
                    if self.links.count > 100 { self.links.removeFirst() }
                    Diagnostics.log("Codex attachment linked to local file")
                }
            }
        }
    }
}
