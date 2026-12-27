import AppKit
import NibtreeCode
import NibtreeTokens

/// The text of one or more live code editors: its characters, lines, colors and history. Each view of it lays it out
/// itself and has a caret and a scroll place of its own, which stay on their text when another view changes it.
@MainActor
final class NCodeEditorStore: NSObject {
    /// Code longer than this is colored away from the main thread, after a pause in typing.
    static let quickly = 20_000
    static let pause = Duration.milliseconds(40)

    let storage = NSTextStorage()
    /// The text is another one, whoever changed it.
    var onchange: (@MainActor () -> Void)?
    /// What Tab puts in, and how wide a tab is.
    var indent: NCodeIndent {
        didSet {
            if indent.tabSize != oldValue.tabSize {
                restyle(font: false)
            }
        }
    }
    /// Where each line starts.
    private(set) var starts = [0]
    var history = NCodeHistory()

    let views = NSHashTable<NCodeEditorText>.weakObjects()
    private(set) var palette = Palette.light
    /// What each ink looks like.
    var looks: [NCodeInk: [NSAttributedString.Key: Any]] = [:]
    private var codeFont = CodeFont.now
    /// How deep the brackets of each part are, for their colors.
    var depths = NCodeDepths()
    /// Which blocks each part is in, to fold them.
    var folding = NCodeFolding()
    /// The ink each unit has now; nil for one that has none yet.
    var inks: [NCodeInk?] = []
    var version = 0
    /// Another number for each other text or other colors.
    var stamp = 0
    var coloring: Task<Void, Never>?
    /// The text as it was before the edit under way: macOS only says which units are new.
    private let before = NSMutableString()
    /// What a view is changing, between its `willChange` and its `didChange`.
    private var edit: Edit?
    /// The store changes the text itself, and knows how.
    private(set) var isPerforming = false
    /// Everything that changes now is one step to undo; nil when nothing is taken together.
    var oneStep: NCodeHistory.Joining?
    /// The inks after the swaps under way.
    private var performedInks: [NCodeInk?]?
    /// The swaps under way, and the view they are made in.
    private var performed: (swaps: [NCodeSwap], view: NCodeEditorText?)?

    /// The fonts of the letters.
    private struct CodeFont: Equatable {
        let family: [String]
        let look: NCodeFont

        @MainActor static var now: CodeFont { CodeFont(family: NTypography.codeNames, look: .current) }
    }

    private struct Edit {
        let view: NCodeEditorText
        let carets: NCodeCarets
        let joining: NCodeHistory.Joining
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

    func onAll(_ work: (NCodeEditorText) -> Void) {
        views.allObjects.forEach(work)
    }

    private func others(than view: NCodeEditorText?) -> [NCodeEditorText] {
        views.allObjects.filter { $0 !== view }
    }

    // MARK: Looks

    var language = NCodeLanguage.plain {
        didSet {
            if language != oldValue {
                depths = NCodeDepths()
                folding = NCodeFolding()
                color()
            }
        }
    }

    func paint(_ next: Palette) {
        guard next != palette else {
            return
        }
        // A palette is another one for other fonts too.
        let (isOtherTheme, last) = (next.themeId != palette.themeId, codeFont)
        palette = next
        codeFont = .now
        if codeFont != last {
            restyle(font: true)
        }
        if isOtherTheme {
            recolor()
        }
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
        let joining = view.composing ?? (view.hasMarkedText() ? .always : .soon)
        edit = Edit(view: view, carets: view.carets, joining: oneStep ?? joining)
    }

    func didChange() {
        views.allObjects.forEach { $0.refold() }
        endEdit()
        finish()
    }

    func endEdit() {
        guard let done = edit else {
            return
        }
        edit = nil
        let step = NCodeHistory.Step(
            swaps: done.swaps, view: ObjectIdentifier(done.view), before: done.carets, after: nil)
        history.add(step, joining: done.joining, at: .now)
        if oneStep != nil, !done.swaps.isEmpty {
            oneStep = .rest
        }
        done.view.moveOthers(done.swaps)
        views.allObjects.forEach { $0.moveClosed(done.swaps) }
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
        performed = (swaps, view)
        storage.beginEditing()
        for swap in swaps {
            storage.replaceCharacters(
                in: NSRange(location: swap.place, length: swap.old.utf16.count),
                with: NSAttributedString(string: swap.new, attributes: attributes(.plain)))
        }
        storage.endEditing()
        isPerforming = false
        performed = nil
        views.allObjects.forEach { $0.refold() }
        performedInks = nil
        if isStep {
            history.add(
                NCodeHistory.Step(
                    swaps: swaps, view: view.map { ObjectIdentifier($0) }, before: before, after: carets),
                joining: joining, at: .now)
        }
        views.allObjects.forEach { $0.moveClosed(swaps) }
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

    func forgetBlocks(from line: Int) {
        depths.forget(from: line)
        folding.forget(from: line)
    }

    // MARK: What changed

    /// Every way the characters can change comes by here: keys, an input method, undo and the app's extensions.
    @objc private func storageChanged() {
        guard storage.editedMask.contains(.editedCharacters) else {
            return
        }
        stamp += 1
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
        forgetBlocks(from: line(at: old.lowerBound))
        starts = NCodeStarts.edited(starts, replacing: old, with: units)
        let new = String(decoding: units, as: UTF16.self)
        let swap = isPerforming ? nil : NCodeSwap(place: old.lowerBound, old: substring(old), new: new)
        // Before macOS lays the new text out, which it does when this is over.
        let view = isPerforming ? performed?.view : edit?.view
        let swaps = isPerforming ? performed?.swaps : swap.map { [$0] }
        views.allObjects.forEach { $0.moveFolds(swaps, isOwn: $0 === view) }
        if let swap {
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
}
