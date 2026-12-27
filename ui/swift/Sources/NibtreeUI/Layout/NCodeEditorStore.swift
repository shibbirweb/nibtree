import AppKit
import NibtreeCode
import NibtreeTokens

/// The text of one or more live code editors: its characters, lines, colors and history. Each view of it lays it out
/// itself and has a caret and a scroll place of its own, which stay on their text when another view changes it.
@MainActor
final class NCodeEditorStore: NSObject {
    /// Code longer than this is colored away from the main thread, after a pause in typing.
    private static let quickly = 20_000
    private static let pause = Duration.milliseconds(40)

    let storage = NSTextStorage()
    /// The text is another one, whoever changed it.
    var onchange: (@MainActor () -> Void)?
    /// What Tab puts in.
    var indent: NCodeIndent
    /// Where each line starts.
    private(set) var starts = [0]
    private(set) var history = NCodeHistory()

    private let views = NSHashTable<NCodeEditorText>.weakObjects()
    private(set) var palette = Palette.light
    /// The ink each unit has now; nil for one that has none yet.
    private var inks: [NCodeInk?] = []
    private var version = 0
    private var coloring: Task<Void, Never>?
    /// The text as it was before the edit under way: macOS only says which units are new.
    private let before = NSMutableString()
    /// What a view is changing, between its `willChange` and its `didChange`.
    private var edit: Edit?
    /// The store changes the text itself, and knows how.
    private(set) var isPerforming = false
    /// The inks after the swaps under way.
    private var performedInks: [NCodeInk?]?

    private struct Edit {
        let view: NCodeEditorText
        let carets: NCodeCarets
        let isComposing: Bool
        var swaps: [NCodeSwap] = []
    }

    init(indent: NCodeIndent = NCodeIndent()) {
        self.indent = indent
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(storageChanged), name: NSTextStorage.didProcessEditingNotification,
            object: storage)
    }

    // MARK: Views

    func add(_ view: NCodeEditorText) { views.add(view) }

    func remove(_ view: NCodeEditorText) { views.remove(view) }

    private func others(than view: NCodeEditorText?) -> [NCodeEditorText] {
        views.allObjects.filter { $0 !== view }
    }

    // MARK: Looks

    var language = NCodeLanguage.plain {
        didSet {
            if language != oldValue {
                color()
            }
        }
    }

    func paint(_ next: Palette) {
        guard next != palette else {
            return
        }
        palette = next
        inks = Array(repeating: nil, count: storage.length)
        if storage.length > Self.quickly {
            // Its colors come a moment later: until then the letters must be seen on the new background.
            storage.setAttributes(attributes(.plain), range: NSRange(location: 0, length: storage.length))
        }
        color()
    }

    // MARK: The text

    /// The first text, which nobody can undo.
    func load(_ value: String) {
        edit = nil
        isPerforming = true
        storage.setAttributedString(
            NSAttributedString(string: NCodeLines.normalized(value), attributes: attributes(.plain)))
        isPerforming = false
        // They all look like that now, so plain text is not laid out a second time for its colors.
        inks = Array(repeating: .plain, count: storage.length)
        history = NCodeHistory()
        color()
    }

    func substring(_ range: Range<Int>) -> String {
        before.substring(with: NSRange(location: range.lowerBound, length: range.count))
    }

    /// A view is about to change the text, by a key, an input method, a paste or a drop.
    func willChange(in view: NCodeEditorText) {
        endEdit()
        others(than: view).forEach { $0.hold() }
        edit = Edit(view: view, carets: view.carets, isComposing: view.hasMarkedText())
    }

    func didChange() {
        endEdit()
        finish()
    }

    private func endEdit() {
        guard let done = edit else {
            return
        }
        edit = nil
        let step = NCodeHistory.Step(
            swaps: done.swaps, view: ObjectIdentifier(done.view), before: done.carets, after: nil)
        history.add(step, joining: done.isComposing ? .always : .soon, at: .now)
        done.view.moveOthers(done.swaps)
        others(than: done.view).forEach { $0.letGo(done.swaps, followsEnd: false) }
    }

    /// Makes swaps of the editor or the app, as one step to undo. `view` is the one that gets `carets`; the others, and
    /// all of them for the app, keep theirs on their text. `followsEnd` keeps a view at the end of the text at its end.
    func perform(
        _ swaps: [NCodeSwap], in view: NCodeEditorText?, carets: NCodeCarets?,
        joining: NCodeHistory.Joining = .never, isStep: Bool = true, followsEnd: Bool = false
    ) {
        guard !swaps.isEmpty else {
            return
        }
        // The input method's words stay as they are; it begins anew.
        for composing in views.allObjects where composing.hasMarkedText() {
            composing.inputContext?.discardMarkedText()
            composing.unmarkText()
        }
        endEdit()
        let others = others(than: view)
        others.forEach { $0.hold() }
        let before = view?.carets ?? NCodeCarets(NCodeCaret(0))
        // Between two swaps the units keep their inks, or a letter at many carets would lay out all between them.
        performedInks = NCodeChanges(swaps: swaps)?.applied(to: inks, new: nil)
        isPerforming = true
        storage.beginEditing()
        for swap in swaps {
            storage.replaceCharacters(
                in: NSRange(location: swap.place, length: swap.old.utf16.count),
                with: NSAttributedString(string: swap.new, attributes: attributes(.plain)))
        }
        storage.endEditing()
        isPerforming = false
        performedInks = nil
        if isStep {
            history.add(
                NCodeHistory.Step(
                    swaps: swaps, view: view.map { ObjectIdentifier($0) }, before: before, after: carets),
                joining: joining, at: .now)
        }
        others.forEach { $0.letGo(swaps, followsEnd: followsEnd) }
        if let view, let carets {
            view.select(carets)
        }
        finish()
    }

    private func finish() {
        color()
        views.allObjects.forEach { $0.changed() }
        onchange?()
    }

    // MARK: Undo

    /// Takes the last step back in the view that asks for it. Only its caret goes where the edit was; for a step of the
    /// app, such as the clean-up of a save, it stays on its text.
    func undo(in view: NCodeEditorText) {
        endEdit()
        guard let step = history.undo() else {
            return
        }
        let swaps = step.swaps.reversed().map(\.reversed)
        let isOwn = step.view == ObjectIdentifier(view)
        let end = swaps.last.map { $0.place + $0.new.utf16.count } ?? 0
        go(swaps, in: view, carets: isOwn ? step.before : NCodeCarets(NCodeCaret(end)), isApps: step.view == nil)
    }

    func redo(in view: NCodeEditorText) {
        endEdit()
        guard let step = history.redo() else {
            return
        }
        go(step.swaps, in: view, carets: step.after ?? NCodeCarets(NCodeCaret(step.end)), isApps: step.view == nil)
    }

    private func go(_ swaps: [NCodeSwap], in view: NCodeEditorText, carets: NCodeCarets, isApps: Bool) {
        perform(swaps, in: isApps ? nil : view, carets: isApps ? nil : carets, isStep: false)
        if !isApps {
            view.showCaret()
        }
    }

    // MARK: What changed

    /// Every way the characters can change comes by here: keys, an input method, undo and the app's extensions.
    @objc private func storageChanged() {
        guard storage.editedMask.contains(.editedCharacters) else {
            return
        }
        let edited = storage.editedRange
        let old = edited.location..<(edited.location + edited.length - storage.changeInLength)
        if let performedInks {
            inks = performedInks
        } else if old.upperBound <= inks.count {
            inks.replaceSubrange(old, with: Array(repeating: nil, count: edited.length))
        }
        if inks.count != storage.length {
            inks = Array(repeating: nil, count: storage.length)
        }
        var units = [UInt16](repeating: 0, count: edited.length)
        storage.mutableString.getCharacters(&units, range: edited)
        starts = NCodeStarts.edited(starts, replacing: old, with: units)
        let new = String(decoding: units, as: UTF16.self)
        if !isPerforming {
            let swap = NCodeSwap(place: old.lowerBound, old: substring(old), new: new)
            if edit == nil {
                // Nobody said it would come, as when an extension changes the text. It can still be undone.
                history.add(
                    NCodeHistory.Step(
                        swaps: [swap], view: nil, before: NCodeCarets(NCodeCaret(0)), after: nil),
                    joining: .never, at: .now)
            } else {
                edit?.swaps.append(swap)
            }
        }
        before.replaceCharacters(in: NSRange(location: old.lowerBound, length: old.count), with: new)
    }

    // MARK: Colors

    private func color() {
        version += 1
        coloring?.cancel()
        // Words being composed keep the input method's underline.
        guard !views.allObjects.contains(where: { $0.hasMarkedText() }) else {
            return
        }
        let (language, turn) = (language, version)
        if storage.length <= Self.quickly {
            apply(NCodeHighlight.inks(storage.string, of: language))
            return
        }
        coloring = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            // Copied after the pause, not with each key.
            guard !Task.isCancelled, let source = self?.storage.string else {
                return
            }
            let next = await Task.detached { NCodeHighlight.inks(source, of: language) }.value
            if let self, turn == self.version {
                self.apply(next)
            }
        }
    }

    /// Changes only what has another ink now, so a key does not lay out the whole text again.
    private func apply(_ next: [NCodeInk]) {
        guard next.count == inks.count, next.count == storage.length else {
            return
        }
        guard next.indices.contains(where: { inks[$0] != next[$0] }) else {
            return
        }
        // New looks take back the layout, and macOS then scrolls to where it guesses the text is.
        views.allObjects.forEach { $0.onhold?() }
        storage.beginEditing()
        var start = 0
        while start < next.count {
            let ink = next[start]
            guard inks[start] != ink else {
                start += 1
                continue
            }
            var stop = start + 1
            while stop < next.count, next[stop] == ink, inks[stop] != ink {
                stop += 1
            }
            storage.setAttributes(attributes(ink), range: NSRange(location: start, length: stop - start))
            start = stop
        }
        storage.endEditing()
        inks = next
        views.allObjects.forEach { $0.onrelease?([], false) }
    }
}
