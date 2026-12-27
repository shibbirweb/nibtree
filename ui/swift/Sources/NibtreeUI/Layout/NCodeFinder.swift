import AppKit
import NibtreeCode
import Observation

/// Find and replace in one pane of a document (`src/lib/editor/findPanel.svelte.ts`): what is looked for, the matches,
/// and what the keys of an `NFindBar` over the pane do. An app shows that bar while `isOpen` and gives it what is here.
/// The last search stays when the bar closes, for Find Next.
@MainActor
@Observable
public final class NCodeFinder {
    public private(set) var isOpen = false
    /// The bar has its Replace row.
    public private(set) var isReplaceOpen = false
    var query = NCodeFindQuery()
    /// "3/12", or what Replace All did.
    public internal(set) var counter = ""
    /// Why nothing is found; the field is red then.
    public internal(set) var problem: String?
    /// The pattern is a mistake.
    public internal(set) var isInvalid = false

    /// Puts the keyboard in the bar's fields.
    @ObservationIgnored public let control = NFindBarControl()
    /// Hears why nothing was selected: a title and a sentence.
    @ObservationIgnored public var onnotice: (@MainActor (_ title: String, _ detail: String) -> Void)?

    @ObservationIgnored weak var code: NCodeEditorText?
    @ObservationIgnored weak var view: NCodeEditorView?
    /// Nil while nothing can be looked for.
    @ObservationIgnored var find: NCodeFind?
    /// Matches that Exclude skips, on their text through edits until the search changes or the bar closes.
    @ObservationIgnored var excluded: [Range<Int>] = []
    /// Typing goes to the first match from here: where the caret was before the search moved it.
    @ObservationIgnored var anchor = 0
    @ObservationIgnored var isJumping = false
    /// Another number for each other text, search or exclusion: what was found before is old then.
    @ObservationIgnored var version = 0
    /// The editor draws right now, and must not be told to draw.
    @ObservationIgnored var isDrawing = false
    @ObservationIgnored var text: NCodeFindText?
    @ObservationIgnored var found: Found?
    @ObservationIgnored var seen: Seen?
    /// The version whose lines in view are looked at in the background, or took too long.
    @ObservationIgnored var seeing: (version: Int, range: Range<Int>)?
    @ObservationIgnored var works: [Work: Task<Void, Never>] = [:]
    @ObservationIgnored var pause: Task<Void, Never>?
    /// What Replace All did, until something changes.
    @ObservationIgnored var notice: String?

    /// The matches of the whole text, as many as the counter goes to.
    struct Found {
        let ranges: [Range<Int>]
        let isCut: Bool
        let version: Int
    }

    /// The matches in a part of the text.
    struct Seen {
        let ranges: [Range<Int>]
        let part: Range<Int>
        let version: Int
    }

    /// What is done one at a time: the next takes the place of the one before.
    enum Work {
        case counting, moving, seeing
    }

    init(of view: NCodeEditorView) {
        self.view = view
        code = view.text
    }

    // MARK: What the bar shows

    /// Whether the text can be typed in; without that there is no Replace row.
    public var canReplace: Bool { code?.isEditable ?? false }

    /// There is something to look for.
    public var isActive: Bool { !query.text.isEmpty && !isInvalid }

    /// One of the bar's fields has the keyboard.
    public var hasKeyboard: Bool { isOpen && control.focused != nil }

    public var search: String {
        get { query.text }
        set {
            var next = query
            next.text = newValue
            set(next, jumps: true)
        }
    }

    public var replacement: String {
        get { query.replacement }
        set {
            var next = query
            next.replacement = newValue
            set(next, jumps: false)
        }
    }

    public var options: NSearchOptions {
        get { NSearchOptions(matchCase: query.matchesCase, wholeWords: query.wholeWords, regex: query.isPattern) }
        set {
            var next = query
            (next.matchesCase, next.wholeWords, next.isPattern) = (
                newValue.matchCase, newValue.wholeWords, newValue.regex
            )
            set(next, jumps: true)
        }
    }

    // MARK: Opening

    /// Cmd+F, or Cmd+R with `replaces`. A short selection is what is looked for then, else the last search stays. In
    /// the bar it only selects the field.
    public func open(replaces: Bool) {
        guard let code else {
            return
        }
        let isInBar = hasKeyboard
        let selection = code.carets.main.range
        var next = query
        if !isInBar, selection.count <= NCodeFindQuery.longestSelection,
            let words = NCodeFindQuery.text(ofSelection: code.store.substring(selection), isPattern: query.isPattern)
        {
            next.text = words
        }
        if !isOpen {
            isOpen = true
            anchor = selection.lowerBound
        }
        setReplace(open: replaces)
        set(next, jumps: false)
        count()
        code.needsDisplay = true
        control.focus(.find, select: true)
    }

    /// The arrow at the left of the bar.
    public func toggleReplace() {
        setReplace(open: !isReplaceOpen)
        control.focus(isReplaceOpen ? .replace : .find, select: false)
    }

    private func setReplace(open: Bool) {
        let isShown = open && canReplace
        if isShown != isReplaceOpen {
            isReplaceOpen = isShown
        }
    }

    /// Escape: the text has the keyboard again.
    public func close() {
        guard isOpen else {
            return
        }
        isOpen = false
        stop()
        (excluded, text, found, seen, notice) = ([], nil, nil, nil, nil)
        version += 1
        makeFind()
        code?.needsDisplay = true
        view?.takeKeyboard()
    }

    /// Its pane goes.
    func stop() {
        pause?.cancel()
        works.values.forEach { $0.cancel() }
        (pause, works, seeing) = (nil, [:], nil)
    }

    // MARK: The search

    /// Another search, from the bar. It `jumps` to the first match, unless only the replacement is another one.
    func set(_ next: NCodeFindQuery, jumps: Bool) {
        guard next != query else {
            return
        }
        let isOther = !next.finds(as: query)
        query = next
        if isOther {
            excluded = []
        }
        version += 1
        makeFind()
        code?.needsDisplay = true
        if isOther, jumps {
            jump()
        }
        if isOpen {
            count()
        }
    }

    /// Reads the search, for the words that the language has now.
    func makeFind() {
        guard let code else {
            return
        }
        do {
            find = try NCodeFind(query, words: NCodeWords(code.language))
            find?.excluded = Set(excluded)
            setProblem(nil)
        } catch {
            find = nil
            setProblem((error as? NCodeFindProblem)?.words ?? "\(error)")
        }
    }

    private func setProblem(_ words: String?) {
        if isInvalid != (words != nil) {
            isInvalid = words != nil
        }
        if let words {
            show("Invalid regex", problem: words)
        }
    }

    func show(_ words: String, problem reason: String? = nil) {
        if counter != words {
            counter = words
        }
        if problem != reason {
            problem = reason
        }
    }

    // MARK: What the pane tells

    /// The caret or the selection is elsewhere.
    func selectionMoved() {
        guard isOpen, let code else {
            return
        }
        if !isJumping {
            anchor = code.carets.main.range.lowerBound
        }
        notice = nil
        showCount()
        code.needsDisplay = true
    }

    /// The text is another one: by these swaps, or nil when all of it is new. The text is being changed right now.
    func textChanges(by swaps: [NCodeSwap]?) {
        version += 1
        (text, notice) = (nil, nil)
        guard !excluded.isEmpty else {
            return
        }
        let steps = swaps.map { swaps in
            NCodeChanges(swaps: swaps).map { [$0] } ?? swaps.compactMap { NCodeChanges(swaps: [$0]) }
        }
        excluded = excluded.compactMap { range in
            guard let steps else {
                return nil
            }
            let moved = steps.reduce(range) { range, step in
                let start = step.moved(range.lowerBound, after: true)
                return start..<max(start, step.moved(range.upperBound))
            }
            return moved.isEmpty ? nil : moved
        }
        find?.excluded = Set(excluded)
    }

    /// The change is over.
    func textChanged() {
        if isOpen {
            count()
        }
    }
}
