import AppKit
import ApplicationServices
import CodexOpenPEHotkeyCore
import Foundation

final class InlineSelectionSlot {
    let processIdentifier: pid_t
    let originalText: String

    private let element: AXUIElement
    private let draft: DraftSelection

    private let rawValue: String?

    private init(rawValue: String? = nil, processIdentifier: pid_t, text: String, element: AXUIElement, draft: DraftSelection) {
        self.processIdentifier = processIdentifier
        self.originalText = text
        self.rawValue = rawValue
        self.element = element
        self.draft = draft
    }

    static func capture() throws -> InlineSelectionSlot {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedValue
        ) == .success,
        let focusedValue else {
            throw InlineSelectionError.focusedControlUnavailable
        }

        let element = focusedValue as! AXUIElement
        guard isSettable(element, attribute: kAXSelectedTextAttribute as CFString),
              isSettable(element, attribute: kAXSelectedTextRangeAttribute as CFString) else {
            throw InlineSelectionError.controlIsNotEditable
        }

        let text = try selectedText(from: element)
        let range = try selectionRange(from: element)
        guard range.length > 0, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw InlineSelectionError.noSelectedText
        }

        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else {
            throw InlineSelectionError.processUnavailable
        }
        let value = try textValue(from: element)
        let reported = NSRange(location: range.location, length: range.length)
        if let draft = try? DraftSelection(document: value, range: reported, selected: text) {
            return InlineSelectionSlot(processIdentifier: pid, text: text, element: element, draft: draft)
        }

        // Rich editors may serialize paragraphs differently in AXValue. Ask for
        // the whole text in the same coordinate system as AXSelectedTextRange.
        guard let ranged = rangedValue(from: element),
              let draft = try? DraftSelection(document: ranged, range: reported, selected: text) else {
            throw InlineTextReplacementError.selectionChanged
        }
        return InlineSelectionSlot(rawValue: value, processIdentifier: pid, text: text, element: element, draft: draft)
    }

    private static func rangedValue(from element: AXUIElement) -> String? {
        var count: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXNumberOfCharactersAttribute as CFString, &count) == .success,
              let length = count as? Int, length > 0 else { return nil }
        var fullRange = CFRange(location: 0, length: length)
        var result: CFTypeRef?
        guard let parameter = AXValueCreate(.cfRange, &fullRange),
              AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                        parameter, &result) == .success,
              let text = result as? String, text.utf16.count == length else { return nil }
        return text
    }

    // AX uses a top-left origin on the primary display, AppKit a bottom-left origin.
    var feedbackAnchor: CGRect? {
        guard let primary = NSScreen.screens.first else { return nil }
        var range: CFTypeRef?
        var bounds: CFTypeRef?
        var rect = CGRect.zero
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success,
           let range,
           AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                      range, &bounds) == .success,
           let bounds, CFGetTypeID(bounds) == AXValueGetTypeID(),
           AXValueGetValue(bounds as! AXValue, .cgRect, &rect), !rect.isEmpty, !rect.isInfinite {
            return CGRect(x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        }
        var position: CFTypeRef?
        var size: CFTypeRef?
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size) == .success,
              let position, let size,
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions) else { return nil }
        return CGRect(x: point.x, y: primary.frame.maxY - point.y - dimensions.height,
                      width: dimensions.width, height: dimensions.height)
    }

    // Only the composer's own attachment row, never messages or the sidebar.
    var arrivingNames: Set<String> { Set(FileArrival.shared.recentFiles(in: element, pendingOnly: true).map(\.lastPathComponent)) }
    var recentFiles: [URL] { FileArrival.shared.recentFiles(in: element) }
    var attachments: [AttachmentReference] {
        Self.chips(in: element).map(\.reference)
    }
    struct Chip {
        let control: AXUIElement
        let reference: AttachmentReference
    }
    static func focusedChips(_ pid: pid_t) -> [Chip]? {
        guard let element = focusedEditableElement(for: pid) else { return nil }
        return chips(in: element)
    }
    private static func chips(in element: AXUIElement) -> [Chip] {
        func attribute(_ node: AXUIElement, _ name: String) -> CFTypeRef? {
            var value: CFTypeRef?
            AXUIElementCopyAttributeValue(node, name as CFString, &value)
            return value
        }
        guard let parent = attribute(element, kAXParentAttribute),
              let row = attribute(parent as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        var controls: [(AXUIElement, String)] = []
        var paths: [String] = []
        var budget = 100
        func visit(_ item: AXUIElement, depth: Int) {
            guard budget > 0, !CFEqual(item, element) else { return }
            budget -= 1
            guard let role = attribute(item, kAXRoleAttribute) as? String,
                  ["AXGroup", "AXButton", "AXImage", "AXLink", "AXStaticText"].contains(role) else { return }
            for key in [kAXURLAttribute, kAXFilenameAttribute] {
                let field = attribute(item, key)
                if let url = field as? URL { paths.append(url.absoluteString) }
                else if let path = field as? String { paths.append(path) }
            }
            if role == "AXGroup", depth < 3,
               let children = attribute(item, kAXChildrenAttribute) as? [AXUIElement] {
                for child in children.prefix(budget) { visit(child, depth: depth + 1) }
            }
            guard role != "AXGroup" else { return }
            for key in [role == "AXStaticText" ? kAXValueAttribute : kAXTitleAttribute, kAXDescriptionAttribute] {
                guard let label = attribute(item, key) as? String,
                      ["移除", "删除附件", "删除文件", "Remove "].contains(where: { label.hasPrefix($0) }),
                      let ref = AttachmentReference.parse(label) else { continue }
                controls.append((item, ref.name))
                break
            }
        }
        for item in row.prefix(100) {
            if CFEqual(item, element) { break }
            visit(item, depth: 0)
        }
        return controls.map { item, name in
            guard controls.filter({ $0.1 == name }).count == 1 else {
                return Chip(control: item, reference: AttachmentReference(name: name, url: nil))
            }
            let linked = FileArrival.shared.url(for: item, name: name)
            let ref = AttachmentReference.resolve(name, paths: paths + (linked.map { [$0.absoluteString] } ?? []))
            return Chip(control: item, reference: ref)
        }
    }

    var stillSelected: Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == processIdentifier,
              let current = Self.focusedEditableElement(for: processIdentifier),
              CFEqual(current, element),
              let range = try? Self.selectionRange(from: current),
              let selected = try? Self.selectedText(from: current),
              selected.utf16.elementsEqual(originalText.utf16),
              let document = try? Self.textValue(from: current) else { return false }
        let reported = NSRange(location: range.location, length: range.length)
        if let rawValue {
            guard rawValue.utf16.elementsEqual(document.utf16),
                  let ranged = Self.rangedValue(from: current) else { return false }
            return draft.matches(document: ranged, range: reported)
        }
        return draft.matches(document: document, range: reported)
    }

    // One native paste keeps the original selection as the editor's undo baseline.
    func replaceWithFinalText(_ text: String) -> Bool {
        guard stillSelected else { return false }
        let board = NSPasteboard.general
        let before = board.changeCount
        let snapshot = PasteboardSnapshot(pasteboard: board)
        guard stillSelected, board.changeCount == before else { return false }
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string),
              item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")) else { return false }
        let cleared = board.clearContents()
        guard board.writeObjects([item]) else {
            snapshot.restore(to: board, ifOwnedAt: cleared)
            return false
        }
        let owned = board.changeCount
        defer { snapshot.restore(to: board, ifOwnedAt: owned) }
        guard stillSelected, board.changeCount == owned, postPasteShortcut() else { return false }
        let confirms = draft.pasteVerifier(for: text)
        let deadline = Date().addingTimeInterval(1)
        repeat {
            Thread.sleep(forTimeInterval: 0.02)
            let value = rawValue == nil ? (try? Self.textValue(from: element)) : Self.rangedValue(from: element)
            if let value, confirms(value) { return true }
        } while Date() < deadline
        return false
    }

    private func postPasteShortcut() -> Bool {
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else {
            return false
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.postToPid(processIdentifier)
        keyUp.postToPid(processIdentifier)
        return true
    }

    static func focusedEditableElement(for processIdentifier: pid_t) -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedValue
        ) == .success,
        let focusedValue else {
            return nil
        }

        let element = focusedValue as! AXUIElement
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success,
              pid == processIdentifier,
              isSettable(element, attribute: kAXSelectedTextAttribute as CFString),
              isSettable(element, attribute: kAXSelectedTextRangeAttribute as CFString) else {
            return nil
        }
        return element
    }

    private static func textValue(from element: AXUIElement) throws -> String {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXValueAttribute as CFString,
            &value
        ) == .success,
        let text = value as? String else {
            throw InlineSelectionError.textValueUnavailable
        }
        return text
    }

    private static func selectedText(from element: AXUIElement) throws -> String {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextAttribute as CFString,
            &value
        ) == .success,
        let text = value as? String else {
            throw InlineSelectionError.selectedTextUnavailable
        }
        return text
    }

    private static func selectionRange(from element: AXUIElement) throws -> CFRange {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextRangeAttribute as CFString,
            &value
        ) == .success,
        let value else {
            throw InlineSelectionError.selectionRangeUnavailable
        }
        let axValue = value as! AXValue
        var range = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &range) else {
            throw InlineSelectionError.selectionRangeUnavailable
        }
        return range
    }

    private static func isSettable(_ element: AXUIElement, attribute: CFString) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute, &settable) == .success && settable.boolValue
    }
}

private struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    init(pasteboard: NSPasteboard) {
        items = pasteboard.pasteboardItems?.map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { type in
                item.data(forType: type).map { (type, $0) }
            })
        } ?? []
    }

    func restore(to pasteboard: NSPasteboard, ifOwnedAt changeCount: Int) {
        guard pasteboard.changeCount == changeCount else { return }
        pasteboard.clearContents()
        let restoredItems = items.map { values -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in values {
                item.setData(data, forType: type)
            }
            return item
        }
        if !restoredItems.isEmpty {
            pasteboard.writeObjects(restoredItems)
        }
    }
}

enum InlineSelectionError: LocalizedError {
    case focusedControlUnavailable
    case controlIsNotEditable
    case noSelectedText
    case selectedTextUnavailable
    case textValueUnavailable
    case selectionRangeUnavailable
    case processUnavailable

    var errorDescription: String? {
        switch self {
        case .focusedControlUnavailable:
            return "Focused text control is unavailable"
        case .controlIsNotEditable:
            return "Focused control does not support inline text replacement"
        case .noSelectedText:
            return "Select prompt text before pressing the configured hotkey"
        case .selectedTextUnavailable:
            return "Selected text could not be read"
        case .textValueUnavailable:
            return "Text control value could not be read"
        case .selectionRangeUnavailable:
            return "Selected text range could not be read"
        case .processUnavailable:
            return "Focused application could not be identified"
        }
    }
}
