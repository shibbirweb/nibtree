import AppKit
import NibtreeCode
import NibtreeTokens

/// The strip beside the scroll bar with a stretch of color for each marked piece of the text
/// (`src/lib/editor/scrollMarkers.ts`). A click goes there.
final class NCodeTickStrip: NSView {
    private unowned let editor: NCodeEditorView
    private var ticks: [NCodeTick] = []
    private var pointed: Int?

    init(editor: NCodeEditorView) {
        self.editor = editor
        super.init(frame: .zero)
        setAccessibilityElement(false)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp, .inVisibleRect],
                owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    func update() {
        let text = editor.text
        guard !text.markPlaces.isEmpty else {
            show([])
            return
        }
        let padding = NCodeEditorLook.paddingY
        show(
            NCodeTick.all(
                text.lineMarks, lineCount: text.lineCount, total: Double(text.textEnd + text.pastEnd),
                track: Double(bounds.height)
            ) { line in
                let box = text.lineBox(line)
                return (Double(box.minY - padding), Double(box.maxY - padding))
            })
    }

    private func show(_ next: [NCodeTick]) {
        if next != ticks {
            ticks = next
            needsDisplay = true
        }
    }

    // MARK: Drawing

    private static func color(_ kind: NCodeMarkKind) -> GMColorToken {
        switch kind {
        case .added: .diffAddedEdge
        case .modified: .diffModifiedEdge
        case .deleted, .conflict: .danger
        case .find: .warning
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        let palette = editor.text.palette
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(bounds)
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: 0, y: 0, width: 1, height: bounds.height))
        for (index, tick) in ticks.enumerated() {
            let inset = index == pointed ? 0
                : tick.kind == .conflict ? GMScrollMarkersTokens.conflictInset : GMScrollMarkersTokens.markInset
            let box = CGRect(
                x: 1 + inset, y: tick.top, width: Double(bounds.width - 1 - 2 * inset), height: tick.height)
            let radius = min(GMScrollMarkersTokens.markRadius, box.height / 2)
            cg.setFillColor(palette.cgColor(Self.color(tick.kind)))
            cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.fillPath()
        }
    }

    // MARK: The mouse

    /// As a scroll bar, also in a window behind others.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The one on top, when some stand over each other.
    private func index(at event: NSEvent) -> Int? {
        let y = Double(convert(event.locationInWindow, from: nil).y)
        return ticks.lastIndex { y >= $0.top && y <= $0.top + $0.height }
    }

    private func point(_ index: Int?) {
        guard index != pointed else {
            return
        }
        pointed = index
        toolTip = index.map { ticks[$0].words }
        (index == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
        needsDisplay = true
    }

    override func mouseEntered(with event: NSEvent) { point(index(at: event)) }

    override func mouseMoved(with event: NSEvent) { point(index(at: event)) }

    override func mouseExited(with event: NSEvent) { point(nil) }

    override func mouseDown(with event: NSEvent) {
        if let index = index(at: event) {
            let line = min(ticks[index].line, editor.text.lineCount - 1)
            editor.text.select(NCodeCarets(NCodeCaret(editor.text.starts[line])))
            editor.wantsMiddle = true
            editor.show(top: Double(line))
        }
    }
}

extension NCodeEditorText {
    /// The marks where they are now, after the edits since they came.
    var lineMarks: [NCodeLineMark] { markPlaces.marks { line(at: min($0, storage.length)) } }
}
