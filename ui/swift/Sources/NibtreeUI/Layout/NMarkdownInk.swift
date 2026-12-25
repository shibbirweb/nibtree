import AppKit
import CoreText
import NibtreeTokens
import SwiftUI

/// What the reader's pointer adds to a sheet's drawing.
struct NMarkdownMarks: Equatable {
    /// The selected stretch of the sheet's text.
    var selected: Range<Int>?
    /// The link under the pointer, which is underlined.
    var link: Int?
    /// In the rich editor: how far each wide block is scrolled, and what is selected in it.
    var shifts: [Int: CGFloat] = [:]
    var inner: [Int: Range<Int>] = [:]
}

/// Draws a sheet, or the part of it between `top` and the canvas's end, as WebKit paints a page: boxes and baselines
/// on whole device pixels, words at their exact place along the row.
struct NMarkdownInk {
    let sheet: NMarkdownSheet
    let marks: NMarkdownMarks
    /// Where the sheet's top left is in the window: SwiftUI puts the canvas on a whole pixel near it.
    let origin: CGPoint
    /// The first point of the sheet the canvas shows.
    let top: CGFloat
    /// The wide blocks with a scroll view of their own; the others are drawn here, cut at their edge.
    let scrolling: Set<Int>

    @MainActor
    func draw(_ context: GraphicsContext, size: CGSize) {
        let scale = max(1, context.environment.displayScale)
        let palette = context.environment.nibtreePalette
        var context = context
        context.translateBy(
            x: origin.x - (origin.x * scale).rounded() / scale,
            y: origin.y - (origin.y * scale).rounded() / scale - top)
        let page = Page(
            palette: palette, scale: scale, origin: origin, marks: marks, seen: (top - 1)...(top + size.height + 1))
        page.draw(sheet, context)
        for (id, wide) in sheet.wides where !scrolling.contains(id) && page.sees(wide.rect) {
            var inner = context
            inner.clip(to: Path(wide.rect))
            let left = wide.rect.minX - (marks.shifts[id] ?? 0)
            inner.translateBy(x: left, y: wide.rect.minY)
            let spot = CGPoint(x: origin.x + left, y: origin.y + wide.rect.minY)
            let own = NMarkdownMarks(selected: marks.inner[id])
            Page(palette: palette, scale: scale, origin: spot, marks: own, seen: 0...wide.rect.height)
                .draw(wide.sheet, inner)
        }
    }

    private struct Page {
        let palette: Palette
        let scale: CGFloat
        let origin: CGPoint
        let marks: NMarkdownMarks
        let seen: ClosedRange<CGFloat>

        func sees(_ rect: CGRect) -> Bool {
            rect.maxY >= seen.lowerBound && rect.minY <= seen.upperBound
        }

        private func snapped(_ value: CGFloat, _ start: CGFloat) -> CGFloat {
            ((value + start) * scale).rounded() / scale - start
        }

        /// The box on whole pixels, each edge on its own as in WebKit.
        private func snapped(_ rect: CGRect) -> CGRect {
            let (left, top) = (snapped(rect.minX, origin.x), snapped(rect.minY, origin.y))
            return CGRect(
                x: left, y: top, width: snapped(rect.maxX, origin.x) - left,
                height: snapped(rect.maxY, origin.y) - top)
        }

        @MainActor
        func draw(_ sheet: NMarkdownSheet, _ context: GraphicsContext) {
            let paints = sheet.paints.filter { sees($0.rect) }
            let words = sheet.words.filter { $0.baseline + $0.height >= seen.lowerBound && $0.top <= seen.upperBound }
            context.withCGContext { cg in
                cg.setShouldSmoothFonts(false)
                for paint in paints {
                    fill(paint, in: cg)
                }
                for word in words {
                    write(word, in: cg)
                }
            }
            for paint in paints {
                if case .task(let isDone, let isDocument) = paint.ink {
                    box(paint.rect, isDone: isDone, isDocument: isDocument, context)
                }
            }
        }

        // MARK: Words

        @MainActor
        private func write(_ word: NMarkdownSheet.Word, in cg: CGContext) {
            let baseline = snapped(word.baseline, origin.y)
            draw(word, color: palette.cgColor(word.tone), baseline: baseline, in: cg)
            if let link = marks.link, word.link == link {
                cg.fill(CGRect(x: word.left, y: baseline + 1, width: word.width, height: 1))
            }
            guard let selected = marks.selected, selected.overlaps(word.range) else {
                return
            }
            // The selected part again, on the selection's color.
            let part = selected.clamped(to: word.range)
            let left = part.lowerBound == word.range.lowerBound ? word.left : word.offset(part.lowerBound)
            let right = part.upperBound == word.range.upperBound ? word.left + word.width : word.offset(part.upperBound)
            let rect = CGRect(x: left, y: word.top, width: right - left, height: word.height)
            cg.saveGState()
            cg.clip(to: rect)
            cg.setFillColor(NWebKitColors.selection(dark: palette.isDark))
            cg.fill(rect)
            let color = NWebKitColors.selectedText(dark: palette.isDark) ?? palette.cgColor(word.tone)
            draw(word, color: color, baseline: baseline, in: cg)
            cg.restoreGState()
        }

        private func draw(_ word: NMarkdownSheet.Word, color: CGColor, baseline: CGFloat, in cg: CGContext) {
            cg.setFillColor(color)
            cg.saveGState()
            cg.textMatrix = .identity
            cg.translateBy(x: word.left, y: baseline)
            cg.scaleBy(x: 1, y: -1)
            cg.textPosition = .zero
            CTLineDraw(word.line, cg)
            cg.restoreGState()
        }

        // MARK: Boxes

        @MainActor
        private func fill(_ paint: NMarkdownPaint, in cg: CGContext) {
            switch paint.ink {
            case .fill(let tone, let alpha, let radius, let left, let right):
                let color = palette.cgColor(tone)
                cg.setFillColor(alpha == 1 ? color : color.copy(alpha: color.alpha * alpha) ?? color)
                fill(snapped(paint.rect), radius: radius, left: left, right: right, in: cg)
            case .cap(let tone, let radius):
                let rect = snapped(paint.rect)
                let inside = CGRect(
                    x: rect.minX + 1, y: rect.minY + 1, width: rect.width - 2, height: rect.height - 3)
                cg.addPath(Self.rounded(rect, radius))
                cg.addPath(Self.rounded(inside, radius - 1))
                cg.setFillColor(palette.cgColor(tone))
                cg.fillPath(using: .evenOdd)
            case .dashes(let tone, let radius):
                NDashedBorder.draw(
                    snapped(paint.rect), radius: radius, width: 1, color: palette.cgColor(tone), in: cg)
            case .disc(let tone):
                cg.setFillColor(palette.cgColor(tone))
                cg.fillEllipse(in: paint.rect)
            case .circle(let tone):
                cg.setStrokeColor(palette.cgColor(tone))
                cg.setLineWidth(1)
                cg.strokeEllipse(in: paint.rect)
            case .square(let tone):
                cg.setFillColor(palette.cgColor(tone))
                cg.fill(paint.rect)
            case .fold(let isOpen, let tone):
                cg.setFillColor(palette.cgColor(tone))
                cg.addPath(Self.triangle(paint.rect, isOpen: isOpen))
                cg.fillPath()
            case .picture(let image):
                image.draw(in: snapped(paint.rect), context: cg)
            case .note(let note):
                note.draw(in: snapped(paint.rect), exact: paint.rect, palette: palette, scale: scale, cg)
            case .task:
                break
            }
        }

        private func fill(_ rect: CGRect, radius: CGFloat, left: Bool, right: Bool, in cg: CGContext) {
            if radius == 0 || (!left && !right) {
                cg.fill(rect)
                return
            }
            // A side that is not round goes on past the box, which cuts it.
            var shape = rect
            shape.origin.x -= left ? 0 : 2 * radius
            shape.size.width += (left ? 0 : 2 * radius) + (right ? 0 : 2 * radius)
            cg.saveGState()
            cg.clip(to: rect)
            cg.addPath(Self.rounded(shape, radius))
            cg.fillPath()
            cg.restoreGState()
        }

        private static func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
            let corner = max(0, min(radius, rect.width / 2, rect.height / 2))
            return CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        }

        private static func triangle(_ rect: CGRect, isOpen: Bool) -> CGPath {
            let path = CGMutablePath()
            path.move(to: rect.origin)
            path.addLine(to: isOpen ? CGPoint(x: rect.maxX, y: rect.minY) : CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: isOpen ? CGPoint(x: rect.midX, y: rect.maxY) : CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
            return path
        }

        /// A task's box as WebKit draws a checkbox, in the theme's accent for a document (`accent-color`).
        @MainActor
        private func box(_ rect: CGRect, isDone: Bool, isDocument: Bool, _ context: GraphicsContext) {
            var spot = context
            spot.translateBy(x: snapped(rect.minX, origin.x), y: snapped(rect.minY, origin.y))
            let system = NWebKitColors.colors(dark: palette.isDark)
            let colors = NWebKitColors(
                accent: isDocument ? palette.color(.accent) : system.accent, ring: system.ring,
                inside: system.inside, track: system.track)
            NCheckboxBox.paint(spot, colors, mark: isDone ? .check : nil, strength: 1)
        }
    }
}
