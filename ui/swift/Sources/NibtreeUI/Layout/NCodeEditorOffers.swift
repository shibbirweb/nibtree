import AppKit
import NibtreeCode

/// The completion list of a live code editor (`autocompletion` of `@codemirror/autocomplete`): when it opens, what is
/// in it and what its keys do. It opens a moment after a letter, or by Ctrl+Space, and only in the editor with the
/// keyboard. Words are looked for away from the main thread; an answer that comes too late is dropped.
@MainActor
final class NCodeEditorOffers {
    /// CodeMirror's `activateOnTypingDelay`, and its delay after Ctrl+Space.
    private static let delay = Duration.milliseconds(100)
    private static let askedDelay = Duration.milliseconds(50)
    /// Its `interactionDelay`: whoever types that fast did not see the list yet, so Return starts a line.
    private static let unseen = Duration.milliseconds(75)

    unowned let text: NCodeEditorText
    private var search: Task<Void, Never>?
    private var groups: [NCodeOfferGroup] = []
    private(set) var rows: [NCodeOfferRow] = []
    private(set) var selected = 0
    private var opened = ContinuousClock.now
    var list: NCompletionListView?
    /// What closes the list from outside while it is open.
    var watches: [NSObjectProtocol] = []
    var monitor: Any?
    /// A letter is being typed or taken away: the caret moves by that.
    private var isTyping = false
    /// The view may still scroll for the last letter.
    private var isSettling = false

    var isOpen: Bool { !rows.isEmpty }
    /// It waits for a pause in typing, or for the words.
    var isSearching: Bool { search != nil }

    init(text: NCodeEditorText) {
        self.text = text
    }

    // MARK: What happens in the editor

    enum Typing {
        case letter, backspace
    }

    /// Does what a letter or Backspace does, and then looks what that means for the list.
    func whileTyping(_ typed: Typing, _ work: () -> Void) {
        guard text.aids.completes else {
            work()
            return
        }
        let (length, last) = (text.storage.length, isTyping)
        isTyping = true
        work()
        isTyping = last
        guard !text.hasMarkedText(), text.isEditable else {
            close()
            return
        }
        switch typed {
        case .letter: wrote()
        case .backspace: erased(isChanged: length != text.storage.length)
        }
    }

    private func wrote() {
        guard isOpen, groups.allSatisfy({ $0.holds(to: caret, text: units) }) else {
            close()
            // Writing a sentence opens no list.
            if text.aids.completesOnTyping, text.language != .plain, text.language != .md {
                look(isAsked: false)
            }
            return
        }
        refill()
    }

    private func erased(isChanged: Bool) {
        if isOpen {
            groups = groups.filter { caret >= $0.least && $0.holds(to: caret, text: units) }
            refill()
        } else if search != nil, isChanged {
            look(isAsked: false)
        }
    }

    /// The caret went elsewhere, by a key, a click or another view.
    func moved() {
        if !isTyping {
            close()
        }
    }

    func scrolled() {
        if isTyping || isSettling {
            place()
        } else {
            close()
        }
    }

    func close() {
        search?.cancel()
        search = nil
        (groups, rows, selected) = ([], [], 0)
        list?.removeFromSuperview()
        list = nil
        watches.forEach { NotificationCenter.default.removeObserver($0) }
        watches = []
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    // MARK: Keys

    /// Before every other use of a key. False when the list has none for it.
    func take(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if event.keyCode == Key.space, flags == .control {
            guard text.isEditable, text.aids.completes else {
                return false
            }
            close()
            look(isAsked: true)
            return true
        }
        guard flags.isEmpty else {
            return false
        }
        if event.keyCode == Key.escape {
            let isBusy = isOpen || search != nil
            close()
            return isBusy
        }
        guard isOpen, ContinuousClock.now - opened >= Self.unseen else {
            return false
        }
        switch event.keyCode {
        case Key.down: select(selected + 1 < rows.count ? selected + 1 : 0)
        case Key.up: select(selected > 0 ? selected - 1 : rows.count - 1)
        case Key.pageDown: select(min(rows.count - 1, selected + (list?.look.page ?? 1)))
        case Key.pageUp: select(max(0, selected - (list?.look.page ?? 1)))
        case Key.enter, Key.keypadEnter, Key.tab: accept(selected)
        default: return false
        }
        return true
    }

    private enum Key {
        static let (enter, tab, space, escape, keypadEnter): (UInt16, UInt16, UInt16, UInt16, UInt16) =
            (36, 48, 49, 53, 76)
        static let (pageUp, pageDown, down, up): (UInt16, UInt16, UInt16, UInt16) = (116, 121, 125, 126)
    }

    private func select(_ row: Int) {
        selected = row
        show()
    }

    func accept(_ index: Int) {
        guard rows.indices.contains(index), text.isEditable else {
            return
        }
        let row = rows[index]
        close()
        text.make(
            text.store.source.accepted(
                row, at: text.carets, in: text.language, indent: text.store.indent,
                indents: text.aids.indentsOnInput))
    }

    // MARK: Looking for words

    private var caret: Int { text.selection.lowerBound }

    private func units(_ range: Range<Int>) -> [UInt16] {
        let range = range.clamped(to: 0..<text.storage.length)
        var units = [UInt16](repeating: 0, count: range.count)
        text.storage.mutableString.getCharacters(
            &units, range: NSRange(location: range.lowerBound, length: range.count))
        return units
    }

    private func look(isAsked: Bool) {
        search?.cancel()
        search = Task { [weak self] in
            try? await Task.sleep(for: isAsked ? Self.askedDelay : Self.delay)
            guard !Task.isCancelled, let question = self?.question(isAsked: isAsked) else {
                return
            }
            let groups = await Task.detached(priority: .userInitiated) { question.groups() }.value
            // Whatever happened meanwhile cancelled it.
            guard !Task.isCancelled, let self else {
                return
            }
            self.search = nil
            self.open(groups)
        }
    }

    private func question(isAsked: Bool) -> NCodeOfferQuestion? {
        guard text.window?.firstResponder === text, !text.hasMarkedText(), text.isEditable else {
            search = nil
            return nil
        }
        return NCodeOfferQuestion(
            text.store.source, caret: caret, language: text.language, isAsked: isAsked)
    }

    private func open(_ found: [NCodeOfferGroup]) {
        guard text.window?.firstResponder === text, !text.hasMarkedText() else {
            return
        }
        groups = found
        opened = .now
        refill()
    }

    /// The rows for what is typed now. One that somebody went to stays selected.
    private func refill() {
        let last = selected > 0 && rows.indices.contains(selected) ? rows[selected] : nil
        rows = NCodeOffers.rows(groups, to: caret, text: units)
        selected = last.flatMap { last in
            rows.firstIndex { $0.offer == last.offer && $0.start == last.start }
        } ?? 0
        guard isOpen else {
            close()
            return
        }
        isSettling = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.isSettling = false }
        }
        show()
    }
}
