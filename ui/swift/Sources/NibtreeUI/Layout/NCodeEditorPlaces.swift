import AppKit
import NibtreeTokens

/// Where the lines and the selection of a live code editor are, and their backgrounds.
extension NCodeEditorText {
    // MARK: The selection

    override func setSelectedRanges(
        _ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting stillSelectingFlag: Bool
    ) {
        let last = selectedRange()
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        let now = selectedRange()
        if now != last {
            // The end that did not stay is the one that moves.
            let isStart = now.location != last.location && NSMaxRange(now) == NSMaxRange(last)
            head = isStart ? now.location : NSMaxRange(now)
        }
        redraw()
        if now != last {
            onselect?()
        }
    }

    func redraw() {
        needsDisplay = true
        onredraw?()
    }

    /// Without font smoothing, like the resting canvas and the web.
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.cgContext.setShouldSmoothFonts(false)
        super.draw(dirtyRect)
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        onbackground?(rect, cg)
        if marksActiveLine {
            cg.setFillColor(palette.cgColor(.editorActiveLine))
            let active = lineBox(activeLine).onPixels(window?.backingScaleFactor ?? 2)
            cg.fill(CGRect(x: 0, y: active.minY, width: bounds.width, height: active.height))
        }
        let boxes = selectionBoxes()
        if boxes.isEmpty {
            return
        }
        cg.setFillColor(palette.cgColor(.editorSelection))
        for (box, corners) in zip(boxes, NSelectionShape.corners(boxes)) {
            cg.addPath(NSelectionShape.path(box, corners: corners, radius: GMCodeEditorTokens.selectionRadius))
        }
        cg.fillPath()
    }

    // MARK: Edits of the app

    /// Makes edits, which are in the order of the text, as one step to undo.
    func make(_ edits: [NCodeDocument.Edit], selection: NSRange) {
        guard !edits.isEmpty else {
            return
        }
        let ranges = edits.map { NSRange(location: $0.range.lowerBound, length: $0.range.count) }
        breakUndoCoalescing()
        guard shouldChangeText(inRanges: ranges.map { NSValue(range: $0) }, replacementStrings: edits.map(\.text))
        else {
            return
        }
        storage.beginEditing()
        // From the end, so that the places before stay as they are.
        for (range, edit) in zip(ranges, edits).reversed() {
            storage.replaceCharacters(
                in: range, with: NSAttributedString(string: edit.text, attributes: attributes(.plain)))
        }
        storage.endEditing()
        didChangeText()
        breakUndoCoalescing()
        let start = min(selection.location, storage.length)
        let next = NSRange(location: start, length: min(selection.length, storage.length - start))
        setSelectedRange(next)
        head = NSMaxRange(next)
    }

    // MARK: Places

    var lineCount: Int { starts.count }

    private var activeLine: Int { line(at: min(head, storage.length)) }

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

    /// The row that has the character at `index`, in the view.
    private func row(at index: Int) -> CGRect {
        guard let layoutManager else {
            return .zero
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: index)
        return layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            .offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
    }

    /// All rows of a line.
    func lineBox(_ line: Int) -> CGRect {
        let start = starts[line]
        if start >= storage.length {
            // The last line is empty, and has no characters to ask for.
            let top = line == 0 ? textContainerOrigin.y : lineBox(line - 1).maxY
            return CGRect(x: 0, y: top, width: bounds.width, height: NCodeEditorLook.line.height)
        }
        let stop = line + 1 < starts.count ? starts[line + 1] : storage.length
        return row(at: start).union(row(at: max(start, stop - 1)))
    }

    func layOut(through line: Int) {
        let end = line + 1 < starts.count ? starts[line + 1] : storage.length
        layoutManager?.ensureLayout(forCharacterRange: NSRange(location: 0, length: end))
    }

    /// The lines between two heights, with their numbers.
    func lines(from top: CGFloat, to bottom: CGFloat) -> [(number: Int, box: CGRect, isActive: Bool)] {
        guard let layoutManager, let textContainer else {
            return []
        }
        let origin = textContainerOrigin
        let room = CGRect(x: 0, y: top - origin.y, width: Self.endless.width, height: max(1, bottom - top))
        let glyphs = layoutManager.glyphRange(forBoundingRect: room, in: textContainer)
        let first = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil).location
        let active = activeLine
        var found: [(number: Int, box: CGRect, isActive: Bool)] = []
        for index in line(at: min(first, storage.length))..<starts.count {
            let box = lineBox(index)
            if box.minY >= bottom {
                break
            }
            found.append((index + 1, box, index == active))
        }
        return found
    }

    /// The selection as the web draws it: the first row, the full rows between and the last row.
    private func selectionBoxes() -> [CGRect] {
        let range = selectedRange()
        guard range.length > 0, let layoutManager, let textContainer else {
            return []
        }
        let first = row(at: range.location)
        let startGlyph = layoutManager.glyphIndexForCharacter(at: range.location)
        let start = first.minX + layoutManager.location(forGlyphAt: startGlyph).x
        let stop = NSMaxRange(range)
        var last = row(at: stop - 1)
        var end = NCodeEditorLook.codeLeft
        if storage.mutableString.character(at: stop - 1) == .newline {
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
        let lines = wraps ? 0 : CGFloat(lineCount) * NCodeEditorLook.line.height + 2 * NCodeEditorLook.paddingY
        minSize = CGSize(width: wraps ? 0 : room.width, height: max(room.height, lines))
        if wraps, frame.width != room.width {
            setFrameSize(CGSize(width: room.width, height: max(frame.height, room.height)))
        }
        sizeToFit()
    }
}
