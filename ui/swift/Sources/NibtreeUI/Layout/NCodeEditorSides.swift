import AppKit
import NibtreeCode
import NibtreeTokens

/// What stands over the text of a live code editor and beside it: the pinned lines, the minimap and the strip of marks.
/// What is off does not exist.
extension NCodeEditorView {
    /// The room to the right of the text.
    var sideWidth: CGFloat {
        (text.marks.hasMinimap ? GMMinimapTokens.width : 0)
            + (text.marks.hasMarkStrip ? GMScrollMarkersTokens.width : 0)
    }

    /// Makes the views that are on, throws the others away and puts each in its place.
    func placeSides() {
        let marks = text.marks
        if marks.hasMarkStrip {
            let strip = strip ?? NCodeTickStrip(editor: self)
            add(strip)
            self.strip = strip
            strip.frame = CGRect(
                x: max(0, bounds.width - GMScrollMarkersTokens.width), y: 0, width: GMScrollMarkersTokens.width,
                height: bounds.height)
        } else {
            strip?.removeFromSuperview()
            strip = nil
        }
        if marks.hasMinimap {
            let map = map ?? NCodeMapView(editor: self)
            add(map)
            self.map = map
            map.frame = CGRect(
                x: max(0, bounds.width - sideWidth), y: 0, width: GMMinimapTokens.width, height: bounds.height)
        } else {
            map?.removeFromSuperview()
            map = nil
        }
        if marks.hasStickyScroll {
            let pinned = pinned ?? NCodePinnedView(editor: self)
            add(pinned)
            self.pinned = pinned
        } else {
            pinned?.removeFromSuperview()
            pinned = nil
        }
    }

    private func add(_ view: NSView) {
        if view.superview !== self {
            addSubview(view)
        }
    }

    /// The text, its rows, its colors or the place in it are others now.
    func updateSides() {
        guard bounds.height > 0 else {
            return
        }
        pinned?.update()
        map?.update()
        strip?.update()
    }

    // MARK: What they ask

    var clip: CGRect { scroll.contentView.bounds }

    /// The line that begins the row at a height of the text.
    func line(at height: CGFloat) -> Int {
        if text.wraps {
            return max(0, (text.lines(from: height, to: height + 1).first?.number ?? 1) - 1)
        }
        let row = text.seenRows(in: CGRect(x: 0, y: height, width: 1, height: 0)).lowerBound
        return text.codeRows.lines(ofRow: row).lowerBound
    }

    /// Puts the caret in a line, and that so many rows below the top.
    func jump(toLine line: Int, below rows: Int) {
        let place = text.starts[min(max(0, line), text.starts.count - 1)]
        text.select(NCodeCarets(NCodeCaret(place)))
        text.layOut(through: line)
        scroll(to: text.lineBox(line).minY - CGFloat(rows) * text.rowLine.height)
        window?.makeFirstResponder(text)
    }

    func scroll(to height: CGFloat) {
        let most = max(0, text.frame.height - clip.height)
        scroll.contentView.scroll(to: CGPoint(x: clip.minX, y: min(most, max(0, height))))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// The pinned lines cover the first rows: one that must show goes below them.
    func reveal(_ row: CGRect) {
        // Further up other lines may be pinned, so it is looked at twice.
        for _ in 0..<2 {
            guard let pinned, !pinned.isHidden, row.minY < clip.minY + pinned.frame.height, clip.minY > 0 else {
                return
            }
            scroll(to: row.minY - pinned.frame.height)
        }
    }
}
