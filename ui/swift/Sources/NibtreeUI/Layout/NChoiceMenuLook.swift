import NibtreeTokens
import SwiftUI

/// Everything a choice menu draws, laid out as ChoiceMenu.svelte's `.head`, `.separator` and `.choice` rules do.
struct NChoiceMenuLook: Sendable {
    /// The separator's `height: 1px`.
    static let line: CGFloat = 1
    /// How far the separator reaches past the menu on both sides (its negative margin).
    static let bleed = GMChoiceMenuTokens.separatorSpace
    /// A row's room taken by its padding, the radio and the gap after it.
    static let wordsLeft = GMChoiceMenuTokens.itemPaddingX + GMChoiceMenuTokens.radioWidth + GMChoiceMenuTokens.itemGap

    let title: NTextSpec
    /// Nil for an empty status, which takes no room and no gap.
    let status: NTextSpec?
    let labels: [NTextSpec]
    let descriptions: [NTextSpec?]
    let chosen: Int?
    let placed = NChoiceMenuPlaced()

    @MainActor
    init(title: String, status: String, labels: [String], descriptions: [String?], chosen: Int?) {
        let spec = { (text: String, font: NTypography.FontKey, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: false,
                line: NTextMetrics.lineBox(font, lineHeight: nil), tone: tone, strike: false)
        }
        let small = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        let heading = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small, weight: GMFontWeight.semibold)
        let xsmall = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.xsmall)
        self.title = spec(title, heading, .text)
        self.status = status.isEmpty ? nil : spec(status, small, .textDim)
        self.labels = labels.map { spec($0, small, .text) }
        self.descriptions = descriptions.map { text in
            text.flatMap { $0.isEmpty ? nil : spec($0, xsmall, .textDim) }
        }
        self.chosen = chosen
    }

    /// The choice an arrow key goes to, around the ends; with none lit, Down starts at the first and Up at the last.
    /// Nil without choices.
    static func step(from current: Int?, down: Bool, count: Int) -> Int? {
        guard count > 0 else {
            return nil
        }
        let from = current.map { min(max(0, $0), count - 1) } ?? (down ? -1 : 0)
        return NRoving.next(from, count: count, key: down ? .next : .previous)
    }

    /// The head's two widths in `room` (the gap taken off), as a flex row shrinks them: each in proportion to its own
    /// width, but never under its longest word.
    static func shrink(_ wanted: (CGFloat, CGFloat), least: (CGFloat, CGFloat), room: CGFloat) -> (CGFloat, CGFloat) {
        let sum = wanted.0 + wanted.1
        guard sum > room, sum > 0 else {
            return wanted
        }
        let share = max(0, room) / sum
        if wanted.0 * share < least.0 {
            return (least.0, min(wanted.1, max(least.1, room - least.0)))
        }
        if wanted.1 * share < least.1 {
            return (min(wanted.0, max(least.0, room - least.1)), least.1)
        }
        return (wanted.0 * share, wanted.1 * share)
    }

    @MainActor
    private static func natural(_ spec: NTextSpec?) -> CGFloat {
        guard let spec, !spec.text.isEmpty else {
            return 0
        }
        return NTextMetrics.width(of: spec.text, font: spec.font, kerning: 0)
    }

    /// The longest word's width: CSS breaks lines between words only, so a narrower box is overflowed.
    @MainActor
    private static func longestWord(_ spec: NTextSpec?) -> CGFloat {
        guard let spec else {
            return 0
        }
        return spec.text.split(whereSeparator: \.isWhitespace)
            .map { NTextMetrics.width(of: String($0), font: spec.font, kerning: 0) }.max() ?? 0
    }

    /// The menu's width when nothing sets one: its widest line.
    @MainActor
    private var naturalWidth: CGFloat {
        let gap = status == nil ? 0 : GMChoiceMenuTokens.headGap
        let head = Self.natural(title) + gap + Self.natural(status) + 2 * GMChoiceMenuTokens.itemPaddingX
        let words = (labels + descriptions.compactMap { $0 }).map { Self.natural($0) }.max()
        return max(head, words.map { Self.wordsLeft + $0 + GMChoiceMenuTokens.itemPaddingX } ?? 0)
    }

    /// Where everything goes in a menu `width` wide (nil: as wide as it likes).
    @MainActor
    func measure(width: CGFloat?) -> NChoiceMenuMeasure {
        let width = width ?? naturalWidth
        let (paddingX, paddingY) = (GMChoiceMenuTokens.itemPaddingX, GMChoiceMenuTokens.itemPaddingY)
        var measure = NChoiceMenuMeasure(width: width)
        let headHeight = head(width: width, into: &measure)
        measure.separator = 2 * paddingY + headHeight + GMChoiceMenuTokens.separatorSpace
        var y = measure.separator + Self.line + GMChoiceMenuTokens.separatorSpace
        let room = max(0, width - Self.wordsLeft - paddingX)
        for index in labels.indices {
            var bottom = y + paddingY
            bottom += Self.add(labels[index], at: CGPoint(x: Self.wordsLeft, y: bottom), room: room, into: &measure)
            if let description = descriptions[index] {
                bottom += GMChoiceMenuTokens.linesGap
                bottom += Self.add(
                    description, at: CGPoint(x: Self.wordsLeft, y: bottom), room: room, into: &measure)
            }
            let dot = index == chosen ? GMChoiceMenuTokens.radioDot : 0
            let height = max(dot, bottom - y - paddingY) + 2 * paddingY
            measure.rows.append(CGRect(x: 0, y: y, width: width, height: height))
            y += height
        }
        measure.height = y
        return measure
    }

    /// Lays out the title and the status, each centered on the head's height, which it returns without the padding.
    @MainActor
    private func head(width: CGFloat, into measure: inout NChoiceMenuMeasure) -> CGFloat {
        let left = GMChoiceMenuTokens.itemPaddingX
        let gap = status == nil ? 0 : GMChoiceMenuTokens.headGap
        let room = width - 2 * left - gap
        let wanted = (Self.natural(title), Self.natural(status))
        var widths = wanted
        if wanted.0 + wanted.1 > room {
            widths = Self.shrink(wanted, least: (Self.longestWord(title), Self.longestWord(status)), room: room)
        }
        let first = measure.words.count
        let titleHeight = Self.add(title, at: CGPoint(x: left, y: 0), room: widths.0, into: &measure)
        let second = measure.words.count
        var height = titleHeight
        if let status {
            let x = max(left + widths.0 + gap, width - left - widths.1)
            let statusHeight = Self.add(status, at: CGPoint(x: x, y: 0), room: widths.1, into: &measure)
            height = max(titleHeight, statusHeight)
            measure.words[second].spot.y = GMChoiceMenuTokens.itemPaddingY + (height - statusHeight) / 2
        }
        if second > first {
            measure.words[first].spot.y = GMChoiceMenuTokens.itemPaddingY + (height - titleHeight) / 2
        }
        return height
    }

    /// Lays `spec` out in `room` and adds it at `spot`; its height, none for an empty text, like an empty span.
    @MainActor
    private static func add(
        _ spec: NTextSpec, at spot: CGPoint, room: CGFloat, into measure: inout NChoiceMenuMeasure
    ) -> CGFloat {
        guard !spec.text.isEmpty else {
            return 0
        }
        let fits = natural(spec) <= room
        let layout = spec.layout(width: fits ? nil : max(room, longestWord(spec)))
        measure.words.append(.init(layout: layout, line: spec.line, tone: spec.tone, spot: spot))
        return CGFloat(layout.lines.count) * spec.line.height
    }

    /// Draws in a canvas that starts `bleed` left of the menu.
    @MainActor
    func draw(hovered: Int?, focused: Int?, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let measure = placed.measure
        let origin = placed.origin
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        // SwiftUI put the canvas on a whole device pixel; what that took away goes back in.
        let left = Self.bleed + origin.x - pixel(origin.x)
        let top = origin.y - pixel(origin.y)
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(
            CGRect(
                x: pixel(left - Self.bleed), y: pixel(top + measure.separator),
                width: measure.width + 2 * Self.bleed, height: Self.line))
        for (index, row) in measure.rows.enumerated() {
            if index == hovered || index == focused {
                let radius = min(GMRadius.small, row.width / 2, row.height / 2)
                let box = CGRect(
                    x: pixel(left), y: pixel(top + row.minY), width: row.width, height: row.height)
                cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
                cg.setFillColor(palette.cgColor(.hover))
                cg.fillPath()
            }
            if index == chosen {
                let side = GMChoiceMenuTokens.radioDot
                let x = left + GMChoiceMenuTokens.itemPaddingX + (GMChoiceMenuTokens.radioWidth - side) / 2
                cg.setFillColor(palette.cgColor(.text))
                cg.fillEllipse(
                    in: CGRect(x: pixel(x), y: pixel(top + row.midY - side / 2), width: side, height: side))
            }
        }
        for word in measure.words {
            let y = top + word.spot.y
            cg.saveGState()
            cg.translateBy(x: left + word.spot.x, y: y)
            NTextEngine.draw(
                word.layout, line: word.line, color: palette.cgColor(word.tone), strike: nil, scale: scale, in: cg,
                phase: y)
            cg.restoreGState()
        }
    }
}

/// A choice menu laid out for one width, from its top left corner.
struct NChoiceMenuMeasure: Sendable {
    struct Words: Sendable {
        let layout: NTextEngine.Layout
        let line: NLineBox
        let tone: GMColorToken
        var spot: CGPoint
    }

    var width: CGFloat = 0
    var height: CGFloat = 0
    /// The title, the status, then each choice's label and description; empty ones are left out.
    var words: [Words] = []
    /// The separator's top.
    var separator: CGFloat = 0
    var rows: [CGRect] = []
}

/// Where the menu was placed, set by the frame.
final class NChoiceMenuPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var measure = NChoiceMenuMeasure()

    /// The choice at `spot` from the menu's corner, if any (the head and the separator belong to none).
    func index(at spot: CGPoint) -> Int? {
        measure.rows.firstIndex { $0.contains(spot) }
    }
}

/// The menu's size: as wide as the room on offer, like a CSS block; the canvas reaches past it by the separator's
/// bleed.
struct NChoiceMenuFrame: Layout {
    let look: NChoiceMenuLook

    /// The last width asked for and its measure: SwiftUI asks for the size, then places, often with the same width.
    struct Cache {
        var asked: CGFloat??
        var measure = NChoiceMenuMeasure()
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func measure(_ width: CGFloat?, _ cache: inout Cache) -> NChoiceMenuMeasure {
        if let asked = cache.asked, asked == width {
            return cache.measure
        }
        let measure = MainActor.assumeIsolated { look.measure(width: width) }
        cache.asked = .some(width)
        cache.measure = measure
        return measure
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let measure = measure(proposal.width.flatMap { $0.isFinite ? $0 : nil }, &cache)
        return CGSize(width: measure.width, height: measure.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        look.placed.measure = measure(bounds.width, &cache)
        look.placed.origin = bounds.origin
        let bleed = NChoiceMenuLook.bleed
        subviews.first?.place(
            at: CGPoint(x: bounds.minX - bleed, y: bounds.minY), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width + 2 * bleed, height: bounds.height))
    }
}
