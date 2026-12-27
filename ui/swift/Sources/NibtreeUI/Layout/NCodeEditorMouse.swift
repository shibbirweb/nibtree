import AppKit
import NibtreeCode

/// Option+Shift+click adds a caret or takes one away, and Option with a drag selects a rectangle
/// (`rectangularSelection` of `@codemirror/view`). Everything else is left to macOS.
extension NCodeEditorText {
    /// A place of the mouse: past the end of a line it still has a column.
    private struct Corner {
        let line: Int
        let column: Int
    }

    override func mouseDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let adds = flags == [.option, .shift]
        offers.close()
        // macOS does it only in the window in front.
        if window?.firstResponder !== self {
            window?.makeFirstResponder(self)
        }
        if flags.isEmpty, let fold = fold(at: convert(event.locationInWindow, from: nil)) {
            open(fold)
            return
        }
        guard adds || flags == .option else {
            if !others.isEmpty, !flags.contains(.shift) {
                select(NCodeCarets(carets.main))
            }
            super.mouseDown(with: event)
            return
        }
        if hasMarkedText() {
            inputContext?.discardMarkedText()
            unmarkText()
        }
        let start = convert(event.locationInWindow, from: nil)
        let place = characterIndexForInsertion(at: start)
        let before = carets
        if !adds {
            select(NCodeCarets(NCodeCaret(place)))
        } else {
            select(before.removing(at: place) ?? before.adding(NCodeCaret(place)))
        }
        follow(from: start, with: adds ? before : nil)
    }

    /// Until the button is up. A click that hardly moved is a click.
    private func follow(from start: CGPoint, with kept: NCodeCarets?) {
        guard let window else {
            return
        }
        let first = corner(at: start)
        let anchor = characterIndexForInsertion(at: start)
        var hasMoved = false
        while let event = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), event.type != .leftMouseUp {
            let point = convert(event.locationInWindow, from: nil)
            hasMoved = hasMoved || abs(point.x - start.x) > 2 || abs(point.y - start.y) > 2
            guard hasMoved else {
                continue
            }
            autoscroll(with: event)
            let ranges = selectsColumns
                ? rectangle(first, corner(at: point))
                : [NCodeCaret(anchor: anchor, head: characterIndexForInsertion(at: point))]
            // The new ones are first, so the main one is among them.
            select(NCodeCarets(ranges + (kept?.all ?? [])))
        }
    }

    private func corner(at point: CGPoint) -> Corner {
        let place = characterIndexForInsertion(at: point)
        let line = line(at: place)
        let units = units(of: line)
        if place == units.upperBound {
            let column = ((point.x - textContainerOrigin.x) / NCodePage.advance).rounded()
            return Corner(line: line, column: max(0, Int(min(column, 100_000))))
        }
        let column = NCodeColumns.count(self.units(in: units.lowerBound..<place), tabSize: store.indent.tabSize)
        return Corner(line: line, column: column)
    }

    /// The units of a line without its end.
    private func units(of line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : storage.length)
    }

    private func units(in range: Range<Int>) -> [UInt16] {
        var units = [UInt16](repeating: 0, count: range.count)
        storage.mutableString.getCharacters(&units, range: NSRange(location: range.lowerBound, length: range.count))
        return units
    }

    /// A selection in each line between the two; a caret at the end of one that is too short.
    private func rectangle(_ one: Corner, _ other: Corner) -> [NCodeCaret] {
        let columns = (min(one.column, other.column), max(one.column, other.column))
        return (min(one.line, other.line)...max(one.line, other.line)).map { line in
            let own = units(of: line)
            let text = units(in: own)
            let tabSize = store.indent.tabSize
            guard let start = NCodeColumns.place(columns.0, in: text, tabSize: tabSize) else {
                return NCodeCaret(own.upperBound)
            }
            let end = NCodeColumns.place(columns.1, in: text, tabSize: tabSize) ?? text.count
            return NCodeCaret(own.lowerBound + start..<own.lowerBound + max(start, end))
        }
    }

    // MARK: The pointer

    /// A cross while Option is held, as what a drag selects then is a rectangle.
    private var showsCross: Bool { selectsColumns && NSEvent.modifierFlags.contains(.option) }

    override func flagsChanged(with event: NSEvent) {
        super.flagsChanged(with: event)
        window?.invalidateCursorRects(for: self)
        if let window, visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) {
            (showsCross ? NSCursor.crosshair : NSCursor.iBeam).set()
        }
    }

    override func resetCursorRects() {
        if showsCross {
            addCursorRect(visibleRect, cursor: .crosshair)
        } else {
            super.resetCursorRects()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        if showsCross {
            NSCursor.crosshair.set()
        } else {
            super.mouseMoved(with: event)
        }
    }
}
