import AppKit
import NibtreeTokens

/// Where the lines and the selection of a live code editor are, and their backgrounds.
extension NCodeEditorText {
    // MARK: The selection

    override func setSelectedRanges(
        _ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting stillSelectingFlag: Bool
    ) {
        let last = selectedRange()
        let ranges = isPlacing || folds.isEmpty ? ranges : overFolds(ranges, from: last)
        // macOS asks for the rows of a selection, and must not lay them out before those above them. While it takes in
        // a change nothing can be laid out; it moves the selection then too.
        if storage.editedMask.isEmpty, let end = ranges.map({ NSMaxRange($0.rangeValue) }).max() {
            layOut(through: line(at: min(end, storage.length)))
        }
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        guard !isPlacing else {
            return
        }
        let now = selectedRange()
        if now != last, !keepsOthers, !store.isPerforming {
            others = []
        }
        if now != last {
            // The end that did not stay is the one that moves.
            let isStart = now.location != last.location && NSMaxRange(now) == NSMaxRange(last)
            head = isStart ? now.location : NSMaxRange(now)
            forgetClosed()
        }
        redraw()
        if now != last {
            offers.moved()
            finder?.selectionMoved()
            onselect?()
        }
    }

    func redraw() {
        restartBlink()
        needsDisplay = true
        onredraw?()
    }

    /// Without font smoothing, like the resting canvas and the web.
    override func draw(_ dirtyRect: NSRect) {
        layOut(downTo: dirtyRect.maxY)
        readBrackets(in: dirtyRect)
        NSGraphicsContext.current?.cgContext.setShouldSmoothFonts(false)
        // It leaves a clip at the start of the text, which would cut the marks there.
        NSGraphicsContext.saveGraphicsState()
        super.draw(dirtyRect)
        NSGraphicsContext.restoreGraphicsState()
        if let cg = NSGraphicsContext.current?.cgContext {
            drawMarks(in: dirtyRect, cg)
        }
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        onbackground?(rect, cg)
        if marksActiveLine {
            cg.setFillColor(palette.cgColor(.editorActiveLine))
            for line in currentLines(in: rect) {
                let active = lineBox(line).onPixels(window?.backingScaleFactor ?? 2)
                cg.fill(CGRect(x: 0, y: active.minY, width: bounds.width, height: active.height))
            }
        }
        cg.setFillColor(palette.cgColor(.editorSelection))
        for caret in carets(in: rect) where !caret.isEmpty {
            let boxes = selectionBoxes(caret.range)
            for (box, corners) in zip(boxes, NSelectionShape.corners(boxes)) {
                cg.addPath(NSelectionShape.path(box, corners: corners, radius: GMCodeEditorTokens.selectionRadius))
            }
            cg.fillPath()
        }
        drawMatches(in: rect, cg)
        drawFound(in: rect, cg)
        drawBrackets(in: rect)
    }

    // MARK: Places

    var lineCount: Int { starts.count }

    /// The line that has the unit at `index`.
    func line(at index: Int) -> Int { store.line(at: index) }

    /// The row that has the character at `index`, in the view.
    func row(at index: Int) -> CGRect {
        if !wraps {
            return lineBox(line(at: index))
        }
        guard let layoutManager else {
            return .zero
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: index)
        return layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            .offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
    }

    /// All rows of a line, which are those of others too when a fold joins them.
    func lineBox(_ line: Int) -> CGRect {
        if !wraps {
            // Rows are all as tall, so this needs no layout.
            let height = rowLine.height
            return CGRect(
                x: textContainerOrigin.x, y: textContainerOrigin.y + CGFloat(codeRows.row(ofLine: line)) * height,
                width: Self.endless.width, height: height)
        }
        let joined = codeRows.lines(ofRow: codeRows.row(ofLine: line))
        let start = starts[joined.lowerBound]
        if start >= storage.length {
            // The last line is empty, and has no characters to ask for.
            let top = line == 0 ? textContainerOrigin.y : lineBox(line - 1).maxY
            return CGRect(x: 0, y: top, width: bounds.width, height: rowLine.height)
        }
        let stop = joined.upperBound + 1 < starts.count ? starts[joined.upperBound + 1] : storage.length
        return row(at: start).union(row(at: max(start, stop - 1)))
    }

    /// Lays out everything up to a line. After a gap in the layout macOS only guesses where the rows are, and draws
    /// them there.
    func layOut(through line: Int) {
        let line = min(max(0, line), starts.count - 1)
        let end = line + 1 < starts.count ? starts[line + 1] : storage.length
        layoutManager?.ensureLayout(forCharacterRange: NSRange(location: 0, length: end))
    }

    /// Lays out everything down to a height in the view.
    func layOut(downTo bottom: CGFloat) {
        let bottom = min(bottom, Self.endless.height)
        guard wraps else {
            let row = Int(((bottom - textContainerOrigin.y) / rowLine.height).rounded(.up))
            layOut(through: codeRows.lines(ofRow: min(max(0, row), codeRows.count - 1)).upperBound)
            return
        }
        if let layoutManager, let textContainer {
            let room = CGRect(x: 0, y: 0, width: Self.endless.width, height: max(1, bottom - textContainerOrigin.y))
            layoutManager.ensureLayout(forBoundingRect: room, in: textContainer)
        }
    }

    override func scrollRangeToVisible(_ range: NSRange) {
        layOut(through: line(at: min(NSMaxRange(range), storage.length)))
        super.scrollRangeToVisible(range)
        // The end of the text has no letter to ask for.
        onreveal?(caretBox(at: range.location))
    }

    /// The lines between two heights, with their numbers. One behind a fold is in the row of the first.
    func lines(from top: CGFloat, to bottom: CGFloat) -> [(number: Int, box: CGRect, isActive: Bool)] {
        guard let layoutManager, let textContainer else {
            return []
        }
        let origin = textContainerOrigin
        let firstRow: Int
        if !wraps {
            let above = (top - origin.y) / rowLine.height
            firstRow = min(max(0, Int(above.rounded(.down))), codeRows.count - 1)
        } else {
            layOut(downTo: bottom)
            let room = CGRect(x: 0, y: top - origin.y, width: Self.endless.width, height: max(1, bottom - top))
            let glyphs = layoutManager.glyphRange(forBoundingRect: room, in: textContainer)
            let first = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil).location
            firstRow = codeRows.row(ofLine: line(at: min(first, storage.length)))
        }
        let active = activeLines(in: CGRect(x: 0, y: top, width: 1, height: max(1, bottom - top)))
        var found: [(number: Int, box: CGRect, isActive: Bool)] = []
        for row in firstRow..<codeRows.count {
            let lines = codeRows.lines(ofRow: row)
            let box = lineBox(lines.lowerBound)
            if box.minY >= bottom {
                break
            }
            found.append((lines.lowerBound + 1, box, active.contains { lines.contains($0) }))
        }
        return found
    }

    /// The selection as the web draws it: the first row, the full rows between and the last row.
    private func selectionBoxes(_ selected: Range<Int>) -> [CGRect] {
        let range = NSRange(location: selected.lowerBound, length: selected.count)
        guard range.length > 0, let layoutManager, let textContainer else {
            return []
        }
        let first = row(at: range.location)
        let startGlyph = layoutManager.glyphIndexForCharacter(at: range.location)
        let start = first.minX + layoutManager.location(forGlyphAt: startGlyph).x
        let stop = NSMaxRange(range)
        var last = row(at: stop - 1)
        var end = NCodeEditorLook.codeLeft
        if let fold = folds.covering(stop - 1) {
            end = signBox(of: fold).maxX
        } else if storage.mutableString.character(at: stop - 1) == .newline {
            // It ends at the start of the next line.
            last = CGRect(x: last.minX, y: last.maxY, width: last.width, height: last.height)
        } else {
            let glyph = layoutManager.glyphIndexForCharacter(at: stop - 1)
            let box = layoutManager.boundingRect(
                forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
            end = box.maxX + textContainerOrigin.x
        }
        if abs(last.minY - first.minY) < 1 {
            return [CGRect(x: start, y: first.minY, width: end - start, height: first.height)]
        }
        let (left, right) = (NCodeEditorLook.codeLeft, bounds.width - NCodeEditorLook.codeRight)
        let boxes = [
            CGRect(x: start, y: first.minY, width: max(0, right - start), height: first.height),
            CGRect(x: left, y: first.maxY, width: right - left, height: max(0, last.minY - first.maxY)),
            CGRect(x: left, y: last.minY, width: end - left, height: last.height),
        ]
        return boxes.filter { $0.width > 0.1 && $0.height > 0.1 }
    }

    // MARK: Size

    /// The code with its padding, before it fills the editor.
    var codeSize: CGSize {
        guard let layoutManager, let textContainer else {
            return .zero
        }
        let padding = CGSize(
            width: NCodeEditorLook.codeLeft + NCodeEditorLook.codeRight, height: 2 * NCodeEditorLook.paddingY)
        layoutManager.ensureLayout(for: textContainer)
        let used = layoutManager.usedRect(for: textContainer)
        let height = lineBox(starts.count - 1).maxY - textContainerOrigin.y
        return CGSize(width: used.width + padding.width, height: height + padding.height)
    }

    /// Never smaller than the room it scrolls in, so a click under the code lands in it. The layout manager only
    /// lays out the lines it was asked for, so the height of a long text comes from its lines, which are all as tall.
    func fill(_ room: CGSize) {
        self.room = room
        let lines = wraps ? 0 : CGFloat(codeRows.count) * rowLine.height + 2 * NCodeEditorLook.paddingY
        minSize = CGSize(width: wraps ? 0 : room.width, height: max(room.height, lines > 0 ? lines + pastEnd : 0))
        // With gaps in the layout macOS guesses the height, which is known here.
        maxSize = CGSize(width: Self.endless.width, height: wraps ? Self.endless.height : minSize.height)
        if wraps, frame.width != room.width {
            setFrameSize(CGSize(width: room.width, height: max(frame.height, room.height)))
        }
        sizeToFit()
    }

    /// The room under the text with which its last line can be at the top, as `scrollPastEnd` of CodeMirror has it.
    var pastEnd: CGFloat {
        guard marks.scrollsPastEnd, let room else {
            return 0
        }
        return max(0, room.height - rowLine.height - NCodeEditorLook.paddingY - 0.5)
    }

    /// The end of the text with the padding, above that room.
    var textEnd: CGFloat {
        lineBox(starts.count - 1).maxY + NCodeEditorLook.paddingY
    }

    /// Rows that wrap have a height only macOS knows, which it gives here.
    override func setConstrainedFrameSize(_ desiredSize: NSSize) {
        let more = wraps ? pastEnd : 0
        super.setConstrainedFrameSize(CGSize(width: desiredSize.width, height: desiredSize.height + more))
    }
}

extension NCodeEditorStore {
    /// The line that has the unit at `index`.
    func line(at index: Int) -> Int {
        var (low, high) = (0, starts.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= index {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }
}
