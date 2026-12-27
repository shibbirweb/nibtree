import AppKit
import NibtreeCode
import NibtreeTokens

/// The minimap: a small picture of the text beside its scroll bar (`src/lib/editor/minimap.ts`). One picture holds the
/// lines that show and some more, so a scroll only moves it and the slider.
final class NCodeMapView: NSView {
    private unowned let editor: NCodeEditorView
    private let picture: NCodeMapPicture
    private let slider = NCodeMapSlider()
    private var layoutNow: NCodeMap.Layout?
    /// Edits paint it at most this often.
    private static let pause = Duration.milliseconds(150)
    private var paintedAt = ContinuousClock.now
    private var waiting: Task<Void, Never>?
    private var drag: (y: CGFloat, top: Double)?

    init(editor: NCodeEditorView) {
        self.editor = editor
        picture = NCodeMapPicture(text: editor.text)
        super.init(frame: .zero)
        clipsToBounds = true
        setAccessibilityElement(false)
        addSubview(picture)
        addSubview(slider)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    private var lineCount: Int { editor.text.lineCount }
    private var visible: Double { max(1, Double(editor.clip.height / editor.text.rowLine.height)) }

    func update() {
        let next = NCodeMap.Layout(
            lineCount: lineCount, top: editor.topLine ?? 0, visible: visible, height: Double(bounds.height))
        layoutNow = next
        slider.palette = editor.text.palette
        slider.frame = CGRect(x: 1, y: next.sliderTop, width: Double(bounds.width) - 1, height: next.sliderHeight)
        let stamp = editor.text.store.stamp
        let covers = picture.painted?.covers(next) ?? false
        if !covers || (stamp != picture.stamp && ContinuousClock.now - paintedAt >= Self.pause) {
            picture.paint(NCodeMap.Painted(next, lineCount: lineCount), stamp)
            paintedAt = .now
        } else if stamp != picture.stamp, waiting == nil {
            // After an edit the old picture stays for a moment.
            waiting = Task { [weak self] in
                try? await Task.sleep(for: Self.pause)
                self?.waiting = nil
                self?.update()
            }
        }
        if let painted = picture.painted {
            picture.frame = CGRect(
                x: 1, y: -painted.shift(next), width: Double(bounds.width) - 1,
                height: Double(painted.lineCount) * NCodeMap.row)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        let palette = editor.text.palette
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(bounds)
        cg.setFillColor(NCodeEditorText.share(0.6, of: palette.cgColor(.borderStrong)))
        cg.fill(CGRect(x: 0, y: 0, width: 1, height: bounds.height))
    }

    // MARK: The mouse

    /// As a scroll bar, also in a window behind others.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// All of it is one thing to click.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func mouseEntered(with event: NSEvent) { slider.isPointed = true }

    override func mouseExited(with event: NSEvent) { slider.isPointed = false }

    override func mouseDown(with event: NSEvent) {
        guard let layoutNow else {
            return
        }
        let y = convert(event.locationInWindow, from: nil).y
        var top = editor.topLine ?? 0
        if !(slider.frame.minY...slider.frame.maxY).contains(y) {
            top = layoutNow.top(forClickAt: Double(y), lineCount: lineCount, visible: visible)
            editor.show(top: top)
        }
        drag = (y, top)
        slider.isDragged = true
    }

    /// macOS sends these here until the button is up, wherever the pointer is.
    override func mouseDragged(with event: NSEvent) {
        guard let drag else {
            return
        }
        let distance = convert(event.locationInWindow, from: nil).y - drag.y
        editor.show(
            top: NCodeMap.top(
                from: drag.top, draggedBy: Double(distance), lineCount: lineCount, visible: visible,
                height: Double(bounds.height)))
    }

    override func mouseUp(with event: NSEvent) {
        drag = nil
        slider.isDragged = false
    }

    override func scrollWheel(with event: NSEvent) { editor.text.scrollWheel(with: event) }
}

/// The lines as strokes of their colors. macOS keeps what it drew, which is the one picture.
private final class NCodeMapPicture: NSView {
    private let text: NCodeEditorText
    private(set) var painted: NCodeMap.Painted?
    /// The text it was painted for.
    private(set) var stamp = -1
    private static let left = 4.0

    init(text: NCodeEditorText) {
        self.text = text
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    func paint(_ next: NCodeMap.Painted, _ stamp: Int) {
        (painted, self.stamp) = (next, stamp)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext, let painted else {
            return
        }
        let (source, tabSize) = (text.store.source, text.store.indent.tabSize)
        let columns = Int((Double(bounds.width) - Self.left) / NCodeMap.letter)
        var strokes: [NCodeInk.Tone: [CGRect]] = [:]
        let first = min(painted.firstLine, text.lineCount)
        for line in first..<min(first + painted.lineCount, text.lineCount) {
            // Each unit takes a column or more.
            let units = text.units(ofLine: line)
            let range = units.lowerBound..<min(units.upperBound, units.lowerBound + columns)
            let y = Double(line - first) * NCodeMap.row
            for run in NCodeMap.runs(
                source.slice(range)[...], tones: source.tones(in: range)[...], tabSize: tabSize, columns: columns)
            {
                strokes[run.tone, default: []].append(
                    CGRect(
                        x: Self.left + Double(run.column) * NCodeMap.letter, y: y,
                        width: Double(run.length) * NCodeMap.letter, height: NCodeMap.row - 0.5))
            }
        }
        // Always in one order: strokes that touch share a pixel.
        for (tone, strokes) in strokes.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            cg.setFillColor(NCodeEditorText.share(0.8, of: text.palette.cgColor(tone.color)))
            cg.fill(strokes)
        }
    }
}

/// The part of the text that is in view.
private final class NCodeMapSlider: NSView {
    var palette = Palette.light {
        didSet {
            needsDisplay = needsDisplay || palette != oldValue
        }
    }
    var isPointed = false {
        didSet { needsDisplay = true }
    }
    var isDragged = false {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        cg.setFillColor(
            NCodeEditorText.share(isDragged ? 0.2 : isPointed ? 0.14 : 0.09, of: palette.cgColor(.text)))
        cg.fill(bounds)
    }
}
