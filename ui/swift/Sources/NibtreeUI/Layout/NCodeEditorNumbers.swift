import AppKit
import SwiftUI

/// The line numbers, which stay while the code scrolls sideways.
final class NCodeEditorNumbers: NSView {
    private let text: NCodeEditorText
    var palette: Palette? {
        didSet {
            needsDisplay = true
        }
    }

    init(text: NCodeEditorText) {
        self.text = text
        super.init(frame: .zero)
        clipsToBounds = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext, let palette else {
            return
        }
        cg.setFillColor(palette.cgColor(.editorGutter))
        cg.fill(bounds)
        let scale = max(1, window?.backingScaleFactor ?? 2)
        let shift = convert(CGPoint.zero, from: text).y
        let line = NCodeEditorLook.line
        for row in text.lines(from: -shift, to: bounds.height - shift) {
            let top = row.box.minY + shift
            if row.isActive {
                cg.setFillColor(palette.cgColor(.editorActiveLine))
                let box = CGRect(x: 0, y: top, width: bounds.width, height: row.box.height)
                cg.fill(box.onPixels(scale))
            }
            NCodeEditorLook.drawNumber(
                row.number, right: bounds.width, top: top,
                color: palette.cgColor(row.isActive ? .textDim : .editorLineNumber), line: line, scale: scale, in: cg)
        }
    }
}
