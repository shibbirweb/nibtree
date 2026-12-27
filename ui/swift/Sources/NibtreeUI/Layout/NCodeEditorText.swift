import AppKit
import NibtreeCode
import NibtreeTokens

/// The text of a live code editor. macOS edits, selects and scrolls it; this draws the active line and the selection
/// and puts the rows where the web has them. The store holds the characters, which several of these may show.
final class NCodeEditorText: NSTextView {
    /// Hears each edit, with the whole text. Without it nobody makes a copy of the text.
    var onedit: (@MainActor (String) -> Void)?
    /// The caret or the selection moved.
    var onselect: (@MainActor () -> Void)?
    /// It has the keyboard now, or the keyboard went elsewhere.
    var onfocus: (@MainActor () -> Void)?
    var onblur: (@MainActor () -> Void)?
    /// The line numbers may look different now.
    var onredraw: (() -> Void)?
    /// A row must show, wherever something covers the text.
    var onreveal: ((CGRect) -> Void)?
    /// The code may have another size now.
    var onresize: (() -> Void)?
    /// Colors behind the rows, such as a merge's chunks: drawn under the selection, in the part that is asked for.
    var onbackground: (@MainActor (CGRect, CGContext) -> Void)?
    /// Another view is about to change the text, and did: the scroll place stays on its line.
    var onhold: (@MainActor () -> Void)?
    var onrelease: (@MainActor (_ swaps: [NCodeSwap], _ followsEnd: Bool) -> Void)?
    var marksActiveLine = true
    /// What it draws around the letters (`NCodeEditorMarks.swift`).
    var marks = NCodeMarks() {
        didSet {
            if marks != oldValue {
                marksChanged(from: oldValue)
            }
        }
    }

    static let endless = CGSize(width: 10_000_000, height: 10_000_000)

    /// A text view made with a container does not hold its text.
    let store: NCodeEditorStore
    /// Takes the layout once the view is gone, as the store's text may stay for others.
    private var rest: NSTextStorage?
    var setter: NCodeEditorSetter
    /// The room of a row, as its text is laid out now.
    var rowLine = NCodeEditorLook.line
    /// The end of the selection that moves, whose line is the active one.
    var head = 0
    private(set) var palette = Palette.light
    /// The carets beside the selection of macOS, in the order of the text; mostly none (`NCodeEditorCarets.swift`).
    var others: [NCodeCaret] = []
    /// The editor puts the selection somewhere itself, so nobody hears of it yet.
    var isPlacing = false
    /// macOS changes the text at the selection, and the other carets stay.
    var keepsOthers = false
    /// Set while a key only asks macOS what it would delete.
    var asked: [NCodeChange]?
    /// What this view hides of the text (`NCodeEditorFolds.swift`).
    var folds = NCodeFolds()
    /// The rows of the lines, without those that wrapping adds.
    var codeRows = NCodeRows(lineCount: 1)
    /// Lines that are marked on the scroll bar.
    var markPlaces = NCodeMarkPlaces()
    /// What must be laid out again after an edit in a fold.
    var refolded: [Range<Int>] = []
    /// Where up and down want to be, for the carets they left.
    var columns: (carets: NCodeCarets, places: [CGFloat])?
    /// How the carets look, and their views (`NCodeEditorCaretPaint.swift`).
    var cursor = NCodeCursor() {
        didSet {
            if cursor != oldValue {
                restartBlink()
            }
        }
    }
    var caretViews: [NCodeCaretView] = []
    var blinksAnew = true
    /// What Option with a drag selects is a rectangle.
    var selectsColumns = true
    /// Asked for each key before the editor's own: the app's commands with the keys they have now. With it the editor
    /// leaves out its own keys for commands.
    var onkey: (@MainActor (NSEvent) -> Bool)?
    /// What the editor does by itself while somebody types.
    var aids = NCodeAids() {
        didSet {
            if aids != oldValue {
                needsDisplay = true
            }
        }
    }
    /// Whose signs a comment has, for a text that is shown plain.
    var commentLanguage: NCodeLanguage?
    /// Ctrl or Cmd with the wheel, or a pinch (`NCodeEditorZoom.swift`).
    var onzoom: (@MainActor (_ distance: Double, _ isInLines: Bool) -> Void)?
    /// What the find bar over it looks for (`NCodeEditorFound.swift`).
    weak var finder: NCodeFinder?
    /// Where closing brackets are that nobody typed (`NCodeEditorTyping.swift`).
    var closed: [Int] = []
    lazy var offers = NCodeEditorOffers(text: self)
    /// How a change of the input method under way joins the one before it.
    var composing: NCodeHistory.Joining?
    /// The carets while another view changes the text.
    var held: NCodeCarets?
    private var isLoading = false
    /// The room it scrolls in, once it was laid out.
    var room: CGSize?
    /// macOS writes nothing into it: the store has the history.
    private let noHistory = UndoManager()

    var storage: NSTextStorage { store.storage }
    var starts: [Int] { store.starts }

    init(store: NCodeEditorStore = NCodeEditorStore()) {
        self.store = store
        let manager = NCodeEditorLayoutManager()
        let container = NSTextContainer(size: NCodeEditorText.endless)
        setter = NCodeEditorSetter(line: NCodeEditorLook.line, top: NCodeEditorLook.paddingY)
        // The setters of a text view write into all of its text, which others may show: it gets the text after them.
        let empty = NSTextStorage()
        empty.addLayoutManager(manager)
        manager.addTextContainer(container)
        // Laying out a long text without gaps takes seconds. With them macOS guesses the places after a gap, so
        // `layOut` leaves none above what is drawn or asked for.
        manager.allowsNonContiguousLayout = true
        manager.delegate = setter
        manager.typesetter = NCodeEditorTypesetter()
        container.lineFragmentPadding = 0
        super.init(frame: .zero, textContainer: container)
        setUp()
        empty.removeLayoutManager(manager)
        store.storage.addLayoutManager(manager)
        typingAttributes = store.attributes(.plain)
        codeRows = NCodeRows(lineCount: store.starts.count)
        manager.rows = { [weak self] in self?.wholeRows($0) ?? $0 }
        store.add(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    private func setUp() {
        isRichText = false
        importsGraphics = false
        usesFontPanel = false
        usesRuler = false
        allowsUndo = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticTextCompletionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isGrammarCheckingEnabled = false
        smartInsertDeleteEnabled = false
        focusRingType = .none
        drawsBackground = true
        // Drawn here, with the web's soft corners.
        selectedTextAttributes = [:]
        // Half of the padding on both sides, which `textContainerOrigin` moves to where the web has it.
        textContainerInset = CGSize(
            width: (NCodeEditorLook.codeLeft + NCodeEditorLook.codeRight) / 2, height: NCodeEditorLook.paddingY)
        maxSize = Self.endless
        isVerticallyResizable = true
        isHorizontallyResizable = true
        font = NCodePage.font(.plain)
        defaultParagraphStyle = NCodeEditorStore.paragraph(tabSize: store.indent.tabSize)
    }

    /// The view goes, and its layout with it.
    func detach() {
        offers.close()
        store.remove(self)
        if let layoutManager {
            let empty = NSTextStorage()
            rest = empty
            store.storage.removeLayoutManager(layoutManager)
            empty.addLayoutManager(layoutManager)
        }
    }

    override var textContainerOrigin: NSPoint {
        CGPoint(x: NCodeEditorLook.codeLeft, y: NCodeEditorLook.paddingY)
    }

    /// Its own, so an undo never reaches another field.
    override var undoManager: UndoManager? { noHistory }

    // MARK: Props

    var language: NCodeLanguage {
        get { store.language }
        set { store.language = newValue }
    }

    var wraps = false {
        didSet {
            guard wraps != oldValue, let textContainer else {
                return
            }
            isHorizontallyResizable = !wraps
            textContainer.widthTracksTextView = wraps
            if !wraps {
                textContainer.size = Self.endless
            }
            onresize?()
        }
    }

    func paint(_ palette: Palette) {
        self.palette = palette
        backgroundColor = NCodeEditorStore.shade(palette.cgColor(.editorBg))
        // All carets are drawn here, as macOS draws only one.
        insertionPointColor = .clear
        store.paint(palette)
        typingAttributes = store.attributes(.plain)
        needsDisplay = true
    }

    // MARK: The text

    /// The first text, which nobody can undo.
    func load(_ value: String) {
        store.load(value)
        setSelectedRange(NSRange(location: 0, length: 0))
        onresize?()
    }

    /// Text set from outside takes the place of all of it, as one step to undo. `onedit` does not hear of it.
    func replace(with value: String) {
        let value = NCodeLines.normalized(value)
        guard value != string else {
            return
        }
        let last = selection
        if isEditable {
            isLoading = true
            let all = NCodeSwap(place: 0, old: store.substring(0..<storage.length), new: value)
            let length = value.utf16.count
            store.perform(
                [all], in: self,
                carets: NCodeCarets(NCodeCaret(min(last.lowerBound, length)..<min(last.upperBound, length))))
            isLoading = false
        } else {
            load(value)
            select(last.clamped(to: 0..<storage.length))
        }
    }

    /// Makes one of the editor's own edits, which can be undone.
    func make(_ edit: NCodeEdit?, joining: NCodeHistory.Joining = .never) {
        guard isEditable, let edit else {
            return
        }
        store.perform(edit.changes.swaps(store.substring), in: self, carets: edit.carets, joining: joining)
        showCaret()
    }

    override func shouldChangeText(inRanges affectedRanges: [NSValue], replacementStrings: [String]?) -> Bool {
        if asked != nil {
            for (range, words) in zip(affectedRanges.map(\.rangeValue), replacementStrings ?? []) {
                asked?.append(NCodeChange(range.location..<NSMaxRange(range), words))
            }
            return false
        }
        guard super.shouldChangeText(inRanges: affectedRanges, replacementStrings: replacementStrings) else {
            return false
        }
        store.willChange(in: self)
        return true
    }

    override func didChangeText() {
        super.didChangeText()
        store.didChange()
    }

    /// The text is another one, by this view or by another.
    func changed() {
        if !wraps, let room {
            // Its height is known now: macOS may scroll to a new last line before the next layout.
            fill(room)
        }
        onresize?()
        redraw()
        finder?.textChanged()
        if !isLoading {
            onedit?(string)
        }
    }
}
