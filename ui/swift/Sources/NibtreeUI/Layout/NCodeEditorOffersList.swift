import AppKit
import NibtreeCode

/// Shows the completion list over the window's content.
extension NCodeEditorOffers {
    func show() {
        guard let content = text.window?.contentView else {
            close()
            return
        }
        let list = list ?? NCompletionListView()
        if self.list == nil {
            self.list = list
            list.onselect = { [weak self] in self?.accept($0) }
            list.setAccessibilityLabel("Completions")
            watch()
        }
        if list.superview !== content {
            content.addSubview(list, positioned: .above, relativeTo: nil)
        }
        let items = rows.map { row in
            NCompletionItem(
                row.offer.label, type: row.offer.kind.flatMap { NCompletionType(rawValue: $0.rawValue) },
                ranges: row.matches)
        }
        list.show(
            NCompletionListLook(items, mostWidth: content.bounds.width * 0.95), selected: selected,
            palette: text.palette)
        place()
    }

    /// A press beside it, a scroll of the text and another size of the window close it.
    private func watch() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated { self?.pressed(event) }
            return event
        }
        let center = NotificationCenter.default
        if let clip = text.enclosingScrollView?.contentView {
            watches.append(
                center.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: nil) {
                    [weak self] _ in
                    MainActor.assumeIsolated { self?.scrolled() }
                })
        }
        for name in [NSWindow.didResizeNotification, NSWindow.didResignKeyNotification] {
            watches.append(
                center.addObserver(forName: name, object: text.window, queue: nil) { [weak self] _ in
                    MainActor.assumeIsolated { self?.close() }
                })
        }
    }

    /// Anywhere but in the list.
    private func pressed(_ event: NSEvent) {
        guard let list, event.window === list.window else {
            close()
            return
        }
        if list.hitTest(list.superview?.convert(event.locationInWindow, from: nil) ?? .zero) == nil {
            close()
        }
    }

    /// Under the start of the word, or above it when there is more room, and always inside the window.
    func place() {
        guard let list, let content = list.superview, let start = rows.map(\.start).min() else {
            return
        }
        let (caret, height) = (text.caretBox(at: start), NCodeEditorLook.letterHeight)
        let letters = CGRect(x: caret.minX, y: caret.midY - height / 2, width: 0, height: height)
        guard text.visibleRect.minY...text.visibleRect.maxY ~= letters.midY else {
            close()
            return
        }
        let (anchor, room, size) = (text.convert(letters, to: content), content.bounds, list.look.size)
        let isFlipped = content.isFlipped
        // Counted from the top, however the window's content counts.
        let top = isFlipped ? anchor.minY - room.minY : room.maxY - anchor.maxY
        let (above, below) = (top, room.height - top - height)
        let goesUp = below < size.height && above > below
        let left = max(0, min(anchor.minX - room.minX, room.width - size.width))
        let edge = max(0, min(goesUp ? top - size.height : top + height, room.height - size.height))
        let reach = NPopupBox.reach
        let y = isFlipped ? room.minY + edge : room.maxY - edge - size.height
        list.frame = CGRect(x: room.minX + left, y: y, width: size.width, height: size.height)
            .insetBy(dx: -reach, dy: -reach)
    }
}
