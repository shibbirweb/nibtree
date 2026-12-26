import AppKit
import NibtreeTokens

/// The text of a live code editor. macOS edits, selects and scrolls it; this draws the active line and the selection,
/// puts the rows where the web has them and colors the code.
final class NCodeEditorText: NSTextView {
    /// Code longer than this is colored away from the main thread, after a pause in typing.
    private static let quickly = 20_000
    private static let pause = Duration.milliseconds(40)

    /// Hears each edit made here, with the whole text. Without it nobody makes a copy of the text.
    var onedit: (@MainActor (String) -> Void)?
    /// The text is another one, whoever changed it.
    var onchange: (@MainActor () -> Void)?
    /// The caret or the selection moved.
    var onselect: (@MainActor () -> Void)?
    /// The keyboard went elsewhere.
    var onblur: (@MainActor () -> Void)?
    /// What Tab puts in.
    var indent = NCodeIndent()
    /// The line numbers may look different now.
    var onredraw: (() -> Void)?
    /// The code may have another size now.
    var onresize: (() -> Void)?
    /// Colors behind the rows, such as a merge's chunks: drawn under the selection, in the part that is asked for.
    var onbackground: (@MainActor (CGRect, CGContext) -> Void)?
    var marksActiveLine = true

    static let endless = CGSize(width: 10_000_000, height: 10_000_000)

    /// A text view made with a container does not hold its text.
    let storage = NSTextStorage()
    private let setter: NCodeEditorSetter
    let history = UndoManager()
    /// Where each line starts.
    private(set) var starts = [0]
    /// The end of the selection that moves, whose line is the active one.
    var head = 0
    private(set) var palette = Palette.light
    /// The ink each unit has now; nil for one that has none yet.
    private var inks: [NCodeInk?] = []
    private var version = 0
    private var coloring: Task<Void, Never>?
    private var isLoading = false

    init() {
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NCodeEditorText.endless)
        setter = NCodeEditorSetter(line: NCodeEditorLook.line, top: NCodeEditorLook.paddingY)
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        manager.allowsNonContiguousLayout = true
        manager.delegate = setter
        container.lineFragmentPadding = 0
        super.init(frame: .zero, textContainer: container)
        setUp()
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
        allowsUndo = true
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
        defaultParagraphStyle = Self.paragraph
        typingAttributes = attributes(.plain)
        NotificationCenter.default.addObserver(
            self, selector: #selector(storageChanged), name: NSTextStorage.didProcessEditingNotification,
            object: storage)
    }

    override var textContainerOrigin: NSPoint {
        CGPoint(x: NCodeEditorLook.codeLeft, y: NCodeEditorLook.paddingY)
    }

    /// Its own, so an undo never reaches another field.
    override var undoManager: UndoManager? { history }

    // MARK: Props

    var language = NCodeLanguage.plain {
        didSet {
            if language != oldValue {
                color()
            }
        }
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
        backgroundColor = Self.shade(palette.cgColor(.editorBg))
        insertionPointColor = Self.shade(palette.cgColor(.editorCursor))
        typingAttributes = attributes(.plain)
        inks = Array(repeating: nil, count: storage.length)
        if storage.length > Self.quickly {
            // Its colors come a moment later: until then the letters must be seen on the new background.
            storage.setAttributes(attributes(.plain), range: NSRange(location: 0, length: storage.length))
        }
        color()
        needsDisplay = true
    }

    private static func shade(_ color: CGColor) -> NSColor { NSColor(cgColor: color) ?? .textColor }

    static let paragraph: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        let line = NCodeEditorLook.line
        style.minimumLineHeight = line.height
        style.maximumLineHeight = line.height
        style.tabStops = []
        style.defaultTabInterval = 4 * NCodePage.advance
        return style
    }()

    func attributes(_ ink: NCodeInk) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NCodePage.font(ink), .foregroundColor: Self.shade(palette.cgColor(ink.tone.color)),
            .paragraphStyle: Self.paragraph,
        ]
        if ink.underline {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        return attributes
    }

    // MARK: The text

    /// The first text, which nobody can undo.
    func load(_ value: String) {
        isLoading = true
        storage.setAttributedString(
            NSAttributedString(string: NCodeLines.normalized(value), attributes: attributes(.plain)))
        isLoading = false
        history.removeAllActions()
        setSelectedRange(NSRange(location: 0, length: 0))
        color()
        onresize?()
    }

    /// Text set from outside takes the place of all of it, as one step to undo. `onedit` does not hear of it.
    func replace(with value: String) {
        let value = NCodeLines.normalized(value)
        guard value != string else {
            return
        }
        let selection = selectedRange()
        let all = NSRange(location: 0, length: storage.length)
        if isEditable, shouldChangeText(in: all, replacementString: value) {
            isLoading = true
            storage.replaceCharacters(in: all, with: NSAttributedString(string: value, attributes: attributes(.plain)))
            didChangeText()
            isLoading = false
        } else {
            load(value)
        }
        let start = min(selection.location, storage.length)
        setSelectedRange(NSRange(location: start, length: min(selection.length, storage.length - start)))
    }

    /// Makes one of the editor's own edits, which can be undone.
    func make(_ edit: NCodeEdit?) {
        guard isEditable, let edit else {
            return
        }
        let range = NSRange(location: edit.range.lowerBound, length: edit.range.count)
        breakUndoCoalescing()
        guard shouldChangeText(in: range, replacementString: edit.text) else {
            return
        }
        storage.replaceCharacters(
            in: range, with: NSAttributedString(string: edit.text, attributes: attributes(.plain)))
        didChangeText()
        breakUndoCoalescing()
        setSelectedRange(NSRange(location: edit.selection.lowerBound, length: edit.selection.count))
        scrollRangeToVisible(selectedRange())
    }

    /// Every way the characters can change comes by here: keys, an input method, undo and the app's extensions.
    @objc private func storageChanged() {
        guard storage.editedMask.contains(.editedCharacters) else {
            return
        }
        let edited = storage.editedRange
        let old = edited.location..<(edited.location + edited.length - storage.changeInLength)
        if old.upperBound <= inks.count {
            inks.replaceSubrange(old, with: Array(repeating: nil, count: edited.length))
        }
        if inks.count != storage.length {
            inks = Array(repeating: nil, count: storage.length)
        }
        var units = [UInt16](repeating: 0, count: edited.length)
        storage.mutableString.getCharacters(&units, range: edited)
        starts = NCodeStarts.edited(starts, replacing: old, with: units)
    }

    override func didChangeText() {
        super.didChangeText()
        color()
        onresize?()
        redraw()
        if !isLoading {
            onedit?(string)
        }
        onchange?()
    }

    // MARK: Colors

    private func color() {
        version += 1
        coloring?.cancel()
        // Words being composed keep the input method's underline.
        guard !hasMarkedText() else {
            return
        }
        let (language, turn) = (language, version)
        if storage.length <= Self.quickly {
            apply(NCodeHighlight.inks(string, of: language))
            return
        }
        coloring = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            // The text is copied after the pause, not with each key.
            guard !Task.isCancelled, let source = self?.string else {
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
    }
}
