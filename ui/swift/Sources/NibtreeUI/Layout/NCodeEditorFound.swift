import AppKit
import NibtreeCode
import NibtreeTokens

/// The matches of the find bar in a live code editor: their colors behind the letters, and the way to one.
extension NCodeEditorText {
    /// Over the selection, as the web's marks are backgrounds of the letters. The shares are those of `theme.ts`.
    func drawFound(in rect: CGRect, _ cg: CGContext) {
        guard let finder, finder.isOpen else {
            return
        }
        let selections = Set(carets.all.map(\.range))
        let (color, scale) = (palette.cgColor(.warning), window?.backingScaleFactor ?? 2)
        for row in rows(in: rect) {
            for match in finder.matches(in: row.units) {
                guard let box = markBox(match, in: row) else {
                    continue
                }
                let isSelected = selections.contains(match)
                cg.setFillColor(Self.share(isSelected ? 0.62 : 0.3, of: color))
                cg.fill(box.onPixels(scale))
                if isSelected {
                    // An outline is around the box.
                    cg.setStrokeColor(Self.share(0.85, of: color))
                    cg.stroke(box.onPixels(scale).insetBy(dx: -0.5, dy: -0.5), width: 1)
                }
            }
        }
    }

    /// It is in a match of the find bar.
    func isFound(_ range: Range<Int>) -> Bool {
        finder?.matches(in: range).contains {
            $0.lowerBound <= range.lowerBound && $0.upperBound >= range.upperBound
        } ?? false
    }

    /// Where the letters of a match are in a row; nil when none is.
    func markBox(_ match: Range<Int>, in row: Row) -> CGRect? {
        let part = match.clamped(to: row.units)
        guard !part.isEmpty else {
            return nil
        }
        let start = caretBox(at: part.lowerBound).minX
        var end = edge(after: part.upperBound - 1)
        if part.upperBound < row.units.upperBound {
            // The box of a letter may reach into the next one. Where the direction changes the next one is elsewhere.
            let next = caretBox(at: part.upperBound).minX
            end = abs(next - end) < NCodePage.advance / 2 ? next : end
        }
        let height = NCodeEditorLook.letterHeight
        let top = row.box.minY + (rowLine.height - height) / 2
        return CGRect(x: min(start, end), y: top, width: abs(end - start), height: height)
    }
}

extension NCodeEditorView {
    /// Shows a match: in the middle when it is out of view, else the text stays where it is.
    func showMatch(_ match: Range<Int>) {
        let first = text.caretBox(at: match.lowerBound)
        let covered = pinned.map { $0.isHidden ? 0 : $0.frame.height } ?? 0
        if first.minY < clip.minY + covered || first.maxY > clip.maxY {
            scroll(to: first.midY - clip.height / 2)
        }
        if !text.wraps {
            let last = text.caretBox(at: match.upperBound)
            let end = last.minY == first.minY ? last.minX : first.minX
            let room = NCodeEditorLook.codeLeft
            // Its start stays in view when it is wider than that.
            let width = min(abs(end - first.minX), max(0, clip.width - 2 * room))
            text.scrollToVisible(
                CGRect(x: min(first.minX, end) - room, y: first.minY, width: width + 2 * room, height: first.height))
        }
        reveal(first)
    }
}
