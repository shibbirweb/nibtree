import AppKit
import NibtreeTokens

/// Everything a completion list draws, worked out as CompletionList.svelte does. The box is drawn `NPopupBox.reach`
/// inside its canvas, whose edge would cut off its shadow.
@MainActor
struct NCompletionListLook {
    private typealias Tokens = GMEditorCompletionTokens
    private static let border = NPopupBox.border
    /// `--code-size`, which the settings change.
    private static var codeSize: CGFloat { NCodeFont.current.size }
    /// `max-height: 16em` with the padding in it.
    private static var mostHeight: CGFloat { 16 * codeSize }
    private static let lineHeight = 1.6
    /// The badge's own font, and its sizes in it.
    private static var badgeSize: CGFloat { codeSize * 0.72 }
    private static var badge: CGFloat { badgeSize * 1.35 }
    private static var badgeGap: CGFloat { badgeSize * 0.6 }
    /// `color-mix(in srgb, <color> 18%, transparent)`.
    private static let badgeShare = 0.18

    private static var font: NTypography.FontKey { NTypography.FontKey(GMTextStyles.code, size: codeSize) }
    private static var strong: NTypography.FontKey {
        NTypography.FontKey(GMTextStyles.code, size: codeSize, weight: GMFontWeight.semibold)
    }
    private static var badgeFont: NTypography.FontKey {
        NTypography.FontKey(GMTextStyles.body, size: badgeSize, weight: GMFontWeight.semibold)
    }

    private static var line: NLineBox { NTextMetrics.lineBox(font, lineHeight: lineHeight) }
    static var rowHeight: CGFloat { line.height + 2 * Tokens.itemPaddingY }
    /// Where a row's words begin in the box, which an editor puts under the start of the word.
    private static var wordsLeft: CGFloat { border + Tokens.itemPaddingLeft + badge + badgeGap }

    let items: [NCompletionItem]
    /// The box with its border, without its shadow.
    let size: CGSize
    let scrolls: Bool

    /// `mostWidth` is the part of the window that it may take.
    init(_ items: [NCompletionItem], mostWidth: CGFloat = .infinity) {
        self.items = items
        let rows = CGFloat(items.count) * Self.rowHeight + 2 * Tokens.listPaddingY
        scrolls = rows > Self.mostHeight + 0.01
        let widest = items.map { Self.width($0.label) }.max() ?? 0
        let bar = scrolls ? GMScrollbarTokens.size : 0
        let width = Self.wordsLeft + widest + Tokens.itemPaddingRight + Self.border + bar
        size = CGSize(
            width: min(max(width, Tokens.minWidth + 2 * Self.border), min(Tokens.maxWidth, mostWidth)),
            height: min(rows, Self.mostHeight) + 2 * Self.border)
    }

    /// Code has letters of one width, so most words need no layout.
    private static func width(_ label: String) -> CGFloat {
        if label.utf8.allSatisfy({ $0 < 128 }) {
            return CGFloat(label.utf8.count) * NCodePage.advance
        }
        return NTextEngine.layout(
            label, font: strong, kerning: 0, tabular: false, truncate: false, width: nil).width
    }

    // MARK: Places

    /// The part of the box that rows are seen in.
    private var room: CGRect {
        CGRect(x: 0, y: 0, width: size.width, height: size.height).insetBy(dx: Self.border, dy: Self.border)
            .offsetBy(dx: NPopupBox.reach, dy: NPopupBox.reach)
    }

    /// The most that its rows scroll.
    var mostTop: CGFloat {
        max(0, CGFloat(items.count) * Self.rowHeight + 2 * Tokens.listPaddingY - room.height)
    }

    /// How many rows Page Up and Page Down go.
    var page: Int { max(2, Int(size.height / Self.rowHeight) - 1) }

    /// Scrolls no more than it must to show a row.
    func top(showing row: Int, from top: CGFloat) -> CGFloat {
        let start = Tokens.listPaddingY + CGFloat(row) * Self.rowHeight
        let least = start + Self.rowHeight - room.height
        return min(mostTop, max(0, min(start, max(top, least))))
    }

    func row(at point: CGPoint, top: CGFloat) -> Int? {
        let room = room
        guard room.contains(point), !scrolls || point.x < room.maxX - GMScrollbarTokens.size else {
            return nil
        }
        let row = Int(((point.y - room.minY + top - Tokens.listPaddingY) / Self.rowHeight).rounded(.down))
        return items.indices.contains(row) ? row : nil
    }

    // MARK: Drawing

    func draw(selected: Int, top: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let box = CGRect(origin: CGPoint(x: NPopupBox.reach, y: NPopupBox.reach), size: size)
        NPopupBox.draw(box, radius: Tokens.radius, palette: palette, in: cg)
        cg.saveGState()
        let (room, radius) = (room, Tokens.radius - Self.border)
        cg.addPath(CGPath(roundedRect: room, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.clip()
        cg.setShouldSmoothFonts(false)
        let first = max(0, Int((top - Tokens.listPaddingY) / Self.rowHeight))
        for row in items.indices.dropFirst(first) {
            let start = room.minY + Tokens.listPaddingY + CGFloat(row) * Self.rowHeight - top
            guard start < room.maxY else {
                break
            }
            let width = room.width - (scrolls ? GMScrollbarTokens.size : 0)
            let place = CGRect(x: room.minX, y: start, width: width, height: Self.rowHeight)
            if row == selected {
                cg.setFillColor(palette.cgColor(.selected))
                cg.fill(place.onPixels(scale))
            }
            draw(items[row], in: place, palette: palette, scale: scale, cg)
        }
        if scrolls {
            drawBar(top: top, palette: palette, in: cg)
        }
        cg.restoreGState()
    }

    private func draw(
        _ item: NCompletionItem, in place: CGRect, palette: Palette, scale: CGFloat, _ cg: CGContext
    ) {
        let line = Self.line
        let baseline = ((place.minY + Tokens.itemPaddingY + line.baseline) * scale).rounded() / scale
        let left = place.minX + Tokens.itemPaddingLeft
        if let badge = NCompletionBadge(item.type) {
            // `vertical-align: middle`: its middle is half an x above the words' baseline.
            let middle = place.minY + Tokens.itemPaddingY + line.baseline - NTypography.nsFont(Self.font).xHeight / 2
            draw(badge, left: left, top: middle - Self.badge / 2, palette: palette, scale: scale, cg)
        }
        let words = words(of: item, palette: palette)
        let start = left + Self.badge + Self.badgeGap
        let limit = Double(place.maxX - Tokens.itemPaddingRight - start)
        var drawn = CTLineCreateWithAttributedString(words)
        if CTLineGetTypographicBounds(drawn, nil, nil, nil) > limit + 0.01, words.length > 0 {
            let color = [NSAttributedString.Key(kCTForegroundColorAttributeName as String): palette.cgColor(.text)]
            let dots = NSMutableAttributedString(
                attributedString: NTextEngine.attributed(
                    "\u{2026}", font: NTypography.nsFont(Self.font), kerning: 0, tabular: false))
            Self.paint(dots, with: color)
            drawn = CTLineCreateTruncatedLine(drawn, limit, .end, CTLineCreateWithAttributedString(dots)) ?? drawn
        }
        Self.draw(drawn, at: CGPoint(x: start, y: baseline), in: cg)
    }

    private static func draw(_ line: CTLine, at place: CGPoint, in cg: CGContext) {
        cg.saveGState()
        cg.textMatrix = .identity
        cg.translateBy(x: place.x, y: place.y)
        cg.scaleBy(x: 1, y: -1)
        cg.textPosition = .zero
        CTLineDraw(line, cg)
        cg.restoreGState()
    }

    /// The label with its typed letters in the accent color.
    private func words(of item: NCompletionItem, palette: Palette) -> NSAttributedString {
        let built = NSMutableAttributedString()
        for part in NHighlightParts.parts(item.label, ranges: item.ranges) {
            let run = NSMutableAttributedString(
                attributedString: NTextEngine.attributed(
                    part.text, font: NTypography.nsFont(part.match ? Self.strong : Self.font), kerning: 0,
                    tabular: false))
            Self.paint(
                run,
                with: [
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String):
                        palette.cgColor(part.match ? .accent : .text)
                ])
            built.append(run)
        }
        return built
    }

    private static func paint(_ words: NSMutableAttributedString, with color: [NSAttributedString.Key: Any]) {
        let all = NSRange(location: 0, length: words.length)
        words.removeAttribute(
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String), range: all)
        words.addAttributes(color, range: all)
    }

    private func draw(
        _ badge: NCompletionBadge, left: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat, _ cg: CGContext
    ) {
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        let color = palette.cgColor(badge.color)
        let circle = CGRect(
            x: snap(left), y: snap(top), width: snap(left + Self.badge) - snap(left),
            height: snap(top + Self.badge) - snap(top))
        cg.setFillColor(color.copy(alpha: color.alpha * Self.badgeShare) ?? color)
        cg.fillEllipse(in: circle)
        let letter = NTextEngine.layout(
            badge.letter, font: Self.badgeFont, kerning: 0, tabular: false, truncate: false, width: nil)
        cg.saveGState()
        cg.translateBy(x: left, y: top)
        NTextEngine.draw(
            letter, line: NTextMetrics.lineBox(Self.badgeFont, lineHeight: 1.35), color: color, strike: nil,
            scale: scale, in: cg, centeredIn: Self.badge, phase: top)
        cg.restoreGState()
    }

    /// The thin bar of base.css, whose thumb is as long as the part of the rows that shows.
    private func drawBar(top: CGFloat, palette: Palette, in cg: CGContext) {
        let room = room
        let share = room.height / (room.height + mostTop)
        let length = max(2 * GMScrollbarTokens.size, room.height * share)
        let start = room.minY + (room.height - length) * (mostTop > 0 ? top / mostTop : 0)
        let thumb = CGRect(
            x: room.maxX - GMScrollbarTokens.size, y: start, width: GMScrollbarTokens.size, height: length
        ).insetBy(dx: GMScrollbarTokens.thumbInset, dy: GMScrollbarTokens.thumbInset)
        let color = palette.cgColor(.textDim)
        cg.setFillColor(color.copy(alpha: color.alpha * 0.35) ?? color)
        let radius = min(GMScrollbarTokens.thumbRadius, thumb.width / 2, thumb.height / 2)
        cg.addPath(CGPath(roundedRect: thumb, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.fillPath()
    }
}

/// The letter of a kind and its color, as `logic/completionBadge.ts` has them.
struct NCompletionBadge {
    let letter: String
    let color: GMColorToken

    init?(_ type: NCompletionType?) {
        switch type {
        case .function: (letter, color) = ("f", .warning)
        case .method: (letter, color) = ("m", .warning)
        case .property: (letter, color) = ("p", .warning)
        case .class: (letter, color) = ("c", .accent)
        case .variable: (letter, color) = ("v", .accent)
        case .namespace: (letter, color) = ("n", .accent)
        case .interface: (letter, color) = ("i", .success)
        case .type: (letter, color) = ("t", .success)
        case .enum: (letter, color) = ("e", .success)
        case .constant: (letter, color) = ("c", .danger)
        case .keyword, .text, nil: return nil
        }
    }
}
