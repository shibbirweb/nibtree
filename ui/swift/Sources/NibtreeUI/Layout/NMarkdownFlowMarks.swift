import CoreText
import NibtreeTokens
import SwiftUI

/// What stands beside the words: the marks of items, and the language of code.
extension NMarkdownFlow {
    @MainActor
    mutating func placeMarks(baseline: CGFloat) {
        for mark in marks {
            place(mark, baseline: baseline)
        }
        marks = []
    }

    @MainActor
    private func place(_ mark: Mark, baseline: CGFloat) {
        let metrics = NMarkdownMetrics.of(mark.face)
        let ascent = Int(metrics.ascent)
        let bullet = NBulletMarker.rect(ascent: ascent, baseline: baseline, left: mark.left)
        switch mark.marker {
        case .disc: paint(bullet, .disc(mark.face.tone))
        case .circle: paint(bullet, .circle(mark.face.tone))
        case .square: paint(bullet, .square(mark.face.tone))
        case .task(let item, let isDone):
            // In the middle of the first line, at the start of the list's indent.
            let side = NCheckboxBox.side
            let rect = CGRect(
                x: mark.left - NMarkdownEditorLook.taskIndent(mark.face.size),
                y: baseline - metrics.baseline + (metrics.height - side) / 2, width: side, height: side)
            paint(rect, .task(isDone: isDone, isDocument: true))
            sheet.presses.append((rect, .task(item)))
        case .number(let number):
            // The browser's marker is the number, a dot and a space, and ends where the words start.
            let font = mark.face.key
            let layout = NTextEngine.layout(
                "\(number). ", font: font, kerning: 0, tabular: true, truncate: false, width: nil)
            guard let line = layout.lines.first else {
                return
            }
            sheet.words.append(
                NMarkdownSheet.Word(
                    line: line, left: mark.left - layout.width, baseline: baseline, width: 0, tone: mark.face.tone,
                    top: baseline, height: 0, range: 0..<0, local: 0, link: nil))
        }
    }

    // MARK: Code

    /// `pre::after` in markdown-rich.css: the language at the right of the last line.
    @MainActor
    func place(_ language: String, in room: CGRect, of box: NMarkdownBox) {
        let look = NMarkdownEditorLook.language
        let layout = NTextEngine.layout(
            language, font: look.font, kerning: 0, tabular: false, truncate: false, width: nil)
        guard let line = layout.lines.first else {
            return
        }
        let top = room.maxY - box.padding.bottom - NMarkdownMetrics.of(box.face).height - look.rise
        sheet.words.append(
            NMarkdownSheet.Word(
                line: line, left: room.maxX - box.padding.trailing - layout.width, baseline: top + look.baseline,
                width: 0, tone: .textFaint, top: top, height: 0, range: 0..<0, local: 0, link: nil))
    }
}
