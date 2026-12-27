import AppKit
import NibtreeCode
import NibtreeTokens

/// Sticky scroll: the first lines of the blocks around the top of the view stay above the text
/// (`src/lib/editor/stickyScroll.ts`). A click goes to one.
final class NCodePinnedView: NSView {
    private unowned let editor: NCodeEditorView
    /// The rest of a longer line is out of view anyway.
    private static let mostUnits = 400

    /// What the lines were looked up for. A scroll within a line changes nothing of it.
    private struct Key: Equatable {
        let top: Int
        let below: [Int]
        let stamp: Int
    }

    private var key: Key?
    private(set) var lines: [Int] = []
    private var pointed: Int?

    init(editor: NCodeEditorView) {
        self.editor = editor
        super.init(frame: .zero)
        isHidden = true
        clipsToBounds = true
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

    private var rowHeight: CGFloat { editor.text.rowLine.height }

    // MARK: Which lines

    func update() {
        let (text, clip) = (editor.text, editor.clip)
        guard clip.minY - NCodeEditorLook.paddingY > 1 else {
            show([])
            return
        }
        let below = (1...NCodeSticky.mostLines).map { editor.line(at: clip.minY + CGFloat($0) * rowHeight) }
        let next = Key(top: editor.line(at: clip.minY), below: below, stamp: text.store.stamp)
        if next != key {
            key = next
            let store = text.store
            let source = store.source
            show(
                store.folding.sticky(
                    top: next.top, below: { below[min($0, below.count) - 1] }, of: source, store.language,
                    tabSize: store.indent.tabSize))
        } else {
            show(lines)
        }
    }

    private func show(_ next: [Int]) {
        if next.isEmpty {
            key = nil
        }
        lines = next
        isHidden = next.isEmpty
        frame = CGRect(
            x: 0, y: 0, width: max(0, editor.bounds.width - editor.sideWidth),
            height: next.isEmpty ? 0 : CGFloat(next.count) * rowHeight + 1)
        needsDisplay = true
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext, !lines.isEmpty else {
            return
        }
        let (text, scale) = (editor.text, max(1, window?.backingScaleFactor ?? 2))
        let (palette, line, gutter) = (text.palette, text.rowLine, editor.gutter)
        cg.setShouldSmoothFonts(false)
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(bounds)
        cg.setFillColor(palette.cgColor(.editorGutter))
        cg.fill(CGRect(x: 0, y: 0, width: gutter, height: bounds.height))
        if let pointed, lines.indices.contains(pointed) {
            cg.setFillColor(palette.cgColor(.hover))
            cg.fill(
                CGRect(x: gutter, y: CGFloat(pointed) * rowHeight, width: bounds.width - gutter, height: rowHeight)
                    .onPixels(scale))
        }
        for (index, number) in lines.enumerated() where number < text.starts.count {
            let top = CGFloat(index) * rowHeight
            if editor.hasNumbers {
                NCodeEditorLook.drawNumber(
                    number + 1, right: gutter - editor.numberInset, top: top,
                    color: palette.cgColor(.editorLineNumber), line: line, scale: scale, in: cg)
            }
            cg.saveGState()
            cg.clip(to: CGRect(x: gutter, y: top, width: max(0, bounds.width - gutter), height: rowHeight))
            // Without `usesLineFragmentOrigin` a text is drawn from its baseline.
            let baseline = ((top + line.baseline) * scale).rounded() / scale
            let left = gutter + NCodeEditorLook.codeLeft - editor.clip.minX
            words(ofLine: number).draw(with: CGRect(x: left, y: baseline, width: 0, height: 0), options: [])
            cg.restoreGState()
        }
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1))
    }

    /// The letters with their colors. Its tabs are spaces, as a text drawn like this knows no tab stops.
    private func words(ofLine line: Int) -> NSAttributedString {
        let text = editor.text
        let units = text.units(ofLine: line)
        let range = NSRange(location: units.lowerBound, length: min(units.count, Self.mostUnits))
        let words = NSMutableAttributedString(attributedString: text.storage.attributedSubstring(from: range))
        let tabSize = text.store.indent.tabSize
        var (index, column) = (0, 0)
        while index < words.length {
            guard words.mutableString.character(at: index) == 9 else {
                (index, column) = (index + 1, column + 1)
                continue
            }
            let count = tabSize - column % tabSize
            words.replaceCharacters(
                in: NSRange(location: index, length: 1), with: String(repeating: " ", count: count))
            (index, column) = (index + count, column + count)
        }
        return words
    }

    // MARK: The mouse

    /// As a scroll bar, also in a window behind others.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func index(at event: NSEvent) -> Int? {
        let index = Int(convert(event.locationInWindow, from: nil).y / rowHeight)
        return lines.indices.contains(index) ? index : nil
    }

    private func point(_ index: Int?) {
        if index != pointed {
            pointed = index
            needsDisplay = true
        }
    }

    override func mouseEntered(with event: NSEvent) { point(index(at: event)) }

    override func mouseMoved(with event: NSEvent) { point(index(at: event)) }

    override func mouseExited(with event: NSEvent) { point(nil) }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    /// It goes to that line, below the pinned ones that stay above it.
    override func mouseDown(with event: NSEvent) {
        if let index = index(at: event) {
            editor.jump(toLine: lines[index], below: index)
        }
    }

    override func scrollWheel(with event: NSEvent) { editor.text.scrollWheel(with: event) }
}
