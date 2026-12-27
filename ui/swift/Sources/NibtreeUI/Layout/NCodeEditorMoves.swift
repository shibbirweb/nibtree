import AppKit
import NibtreeCode

/// Moving all carets of a live code editor.
extension NCodeEditorText {
    /// Each goes where macOS would take it. With Shift only the head moves, from where it is.
    func moveAll(_ name: String, rows: Int = 1, _ move: () -> Void) {
        let extends = name.hasSuffix("AndModifySelection:")
        let all = carets
        let isVertical = ["moveUp", "moveDown"].contains(name.prefix { $0 != ":" && $0 != "A" })
        let columns = columns?.carets == all ? columns?.places ?? [] : []
        var places: [CGFloat] = []
        let next = all.all.enumerated().map { index, caret in
            if isVertical {
                let isDown = name.hasPrefix("moveDown")
                if !caret.isEmpty, !extends {
                    places.append(caretBox(at: isDown ? caret.range.upperBound : caret.range.lowerBound).minX)
                    return NCodeCaret(isDown ? caret.range.upperBound : caret.range.lowerBound)
                }
                places.append(columns.indices.contains(index) ? columns[index] : caretBox(at: caret.head).minX)
                let head = place(from: caret.head, isDown: isDown, column: places[index], rows: rows)
                return NCodeCaret(anchor: extends ? caret.anchor : head, head: head)
            }
            place(extends ? NCodeCaret(caret.head) : caret)
            isPlacing = true
            move()
            isPlacing = false
            let now = selection
            let place = now.lowerBound == caret.head && extends ? now.upperBound : now.lowerBound
            let head = folds.over(place, isForward: place > caret.head)
            return NCodeCaret(anchor: extends ? caret.anchor : head, head: head)
        }
        let moved = NCodeCarets(next, main: all.mainIndex)
        select(moved)
        self.columns = isVertical && moved.all.count == places.count ? (carets, places) : nil
        showCaret()
    }

    /// The place some rows above or below, in the same column.
    private func place(from place: Int, isDown: Bool, column: CGFloat, rows: Int) -> Int {
        let box = caretBox(at: place)
        let y = box.midY + (isDown ? 1 : -1) * CGFloat(rows) * rowLine.height
        if y < textContainerOrigin.y {
            return 0
        }
        layOut(downTo: y)
        if y > lineBox(lineCount - 1).maxY {
            return storage.length
        }
        return characterIndexForInsertion(at: CGPoint(x: column, y: y))
    }

    /// Page Up and Page Down, also with Shift or Option. macOS only scrolls for them without Option.
    static let pages: [String: (isDown: Bool, extends: Bool)] = [
        "scrollPageUp:": (false, false), "scrollPageDown:": (true, false),
        "pageUp:": (false, false), "pageDown:": (true, false),
        "pageUpAndModifySelection:": (false, true), "pageDownAndModifySelection:": (true, true),
    ]

    /// All carets go as many rows as are in view, and the view with them (`cursorPageDown` of `@codemirror/commands`).
    func movePage(isDown: Bool, extends: Bool) {
        let height = rowLine.height
        // Not `visibleRect`: without a window macOS says that far more than the view is visible, too much for an Int.
        let seen = enclosingScrollView?.contentView.bounds ?? bounds
        let rows = max(1, Int((seen.height - 5) / height))
        let top = seen.minY + (isDown ? 1 : -1) * CGFloat(rows) * height
        moveAll((isDown ? "moveDown" : "moveUp") + (extends ? "AndModifySelection:" : ":"), rows: rows) {}
        if let clip = enclosingScrollView?.contentView {
            let most = max(0, frame.height - clip.bounds.height)
            clip.scroll(to: CGPoint(x: clip.bounds.minX, y: min(most, max(0, top))))
            enclosingScrollView?.reflectScrolledClipView(clip)
        }
        showCaret()
    }
}
