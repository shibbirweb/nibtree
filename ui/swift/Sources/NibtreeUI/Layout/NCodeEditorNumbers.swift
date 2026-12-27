import AppKit
import NibtreeCode
import NibtreeTokens
import SwiftUI

/// The line numbers, which stay while the code scrolls sideways, and the arrows that fold beside them.
final class NCodeEditorNumbers: NSView {
    let text: NCodeEditorText
    var palette: Palette? {
        didSet {
            needsDisplay = true
        }
    }
    var hasNumbers = true
    /// How wide the column of the arrows is; 0 without them.
    var arrows: CGFloat = 0
    /// Where the pointer is; nil when it is somewhere else. Open blocks show their arrow only then.
    private var pointer: CGPoint?

    init(text: NCodeEditorText) {
        self.text = text
        super.init(frame: .zero)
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

    // MARK: Drawing

    /// Where the text begins, in this view.
    private var shift: CGFloat { convert(CGPoint.zero, from: text).y }

    /// The rows in view, without those that wrapping adds.
    private var rows: Range<Int> { text.seenRows(in: CGRect(x: 0, y: -shift, width: 1, height: bounds.height)) }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext, let palette else {
            return
        }
        cg.setFillColor(palette.cgColor(.editorGutter))
        cg.fill(bounds)
        let scale = max(1, window?.backingScaleFactor ?? 2)
        let shift = shift
        let line = text.rowLine
        for row in text.lines(from: -shift, to: bounds.height - shift) {
            let top = row.box.minY + shift
            if row.isActive {
                cg.setFillColor(palette.cgColor(.editorActiveLine))
                let box = CGRect(x: 0, y: top, width: bounds.width, height: row.box.height)
                cg.fill(box.onPixels(scale))
            }
            if hasNumbers {
                NCodeEditorLook.drawNumber(
                    row.number, right: bounds.width - arrows, top: top,
                    color: palette.cgColor(row.isActive ? .textDim : .editorLineNumber), line: line, scale: scale,
                    in: cg)
            }
        }
        if arrows > 0 {
            drawArrows(palette, shift, cg)
        }
    }

    private func drawArrows(_ palette: Palette, _ shift: CGFloat, _ cg: CGContext) {
        let side = GMEditorFoldTokens.icon
        cg.setLineWidth(1.3 * side / 10)
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        for (row, arrow) in text.foldArrows(ofRows: rows, isClosedOnly: pointer == nil) {
            let box = box(ofRow: row, shift)
            let isPointed = pointer.map { box.contains($0) } ?? false
            cg.saveGState()
            cg.translateBy(x: box.midX, y: box.minY + text.rowLine.height / 2)
            if case .closed = arrow {
                cg.rotate(by: -.pi / 2)
            }
            // The path of `foldChevron` in its box of 10 by 10, around its middle.
            cg.scaleBy(x: side / 10, y: side / 10)
            cg.move(to: CGPoint(x: -3, y: -1.5))
            cg.addLine(to: CGPoint(x: 0, y: 1.5))
            cg.addLine(to: CGPoint(x: 3, y: -1.5))
            cg.setStrokeColor(palette.cgColor(isPointed ? .text : .textFaint))
            cg.strokePath()
            cg.restoreGState()
        }
    }

    /// The room of an arrow, in this view.
    private func box(ofRow row: Int, _ shift: CGFloat) -> CGRect {
        let own = text.lineBox(text.codeRows.lines(ofRow: row).lowerBound)
        return CGRect(x: bounds.width - arrows, y: own.minY + shift, width: arrows, height: own.height)
    }

    // MARK: The pointer

    override func mouseEntered(with event: NSEvent) { point(at: event) }

    override func mouseMoved(with event: NSEvent) { point(at: event) }

    override func mouseExited(with event: NSEvent) {
        pointer = nil
        needsDisplay = arrows > 0
    }

    private func point(at event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        needsDisplay = arrows > 0
    }

    override func resetCursorRects() {
        if arrows > 0 {
            addCursorRect(
                CGRect(x: bounds.width - arrows, y: 0, width: arrows, height: bounds.height), cursor: .pointingHand)
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        press(at: convert(event.locationInWindow, from: nil))
    }

    /// Folds or opens what begins in the row at a point of this view.
    func press(at point: CGPoint) {
        guard arrows > 0, point.x >= bounds.width - arrows else {
            return
        }
        let row = text.seenRows(in: CGRect(x: 0, y: point.y - shift, width: 1, height: 0)).lowerBound
        guard box(ofRow: row, shift).contains(point),
            let arrow = text.foldArrows(ofRows: row..<row + 1, isClosedOnly: false)[row]
        else {
            return
        }
        text.press(arrow)
    }

    /// On the web the numbers are inside what scrolls.
    override func scrollWheel(with event: NSEvent) {
        text.enclosingScrollView?.scrollWheel(with: event)
    }

    // MARK: Accessibility

    /// A button for each arrow in view, also those that only show below the pointer.
    override func accessibilityChildren() -> [Any]? {
        guard arrows > 0 else {
            return nil
        }
        let shift = shift
        return text.foldArrows(ofRows: rows, isClosedOnly: false).sorted { $0.key < $1.key }.map { row, arrow in
            let line = text.codeRows.lines(ofRow: row).lowerBound + 1
            let button = NCodeFoldButton { [weak self] in self?.text.press(arrow) }
            button.setAccessibilityParent(self)
            button.setAccessibilityRole(.button)
            button.setAccessibilityFrameInParentSpace(box(ofRow: row, shift))
            if case .closed = arrow {
                button.setAccessibilityLabel("Unfold line \(line)")
            } else {
                button.setAccessibilityLabel("Fold line \(line)")
            }
            return button
        }
    }
}

/// An arrow, for VoiceOver.
private final class NCodeFoldButton: NSAccessibilityElement {
    private let press: @MainActor () -> Void

    init(press: @escaping @MainActor () -> Void) {
        self.press = press
        super.init()
    }

    override func accessibilityPerformPress() -> Bool {
        MainActor.assumeIsolated { press() }
        return true
    }
}
