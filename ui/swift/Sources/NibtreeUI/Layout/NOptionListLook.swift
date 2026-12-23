import NibtreeTokens
import SwiftUI

/// An option list's group labels, laid out for its width, and how it draws them and its rows' backgrounds, as
/// OptionList.svelte's `.group-label` and `.option` rules do.
struct NOptionListLook: Sendable {
    /// The list's `1px solid` border.
    nonisolated static let border = 1.0
    /// An option row's padding, around the option's own views.
    nonisolated static let optionInsets = EdgeInsets(
        top: GMOptionListTokens.optionPaddingY, leading: GMOptionListTokens.optionPaddingX,
        bottom: GMOptionListTokens.optionPaddingY, trailing: GMOptionListTokens.optionPaddingX)

    let labels: [NTextSpec]
    /// How many options each group has.
    let counts: [Int]
    let placed = NOptionListPlaced()

    @MainActor
    init(labels: [String], counts: [Int]) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.xsmall, weight: GMFontWeight.semibold)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        self.labels = labels.map { text in
            NTextSpec(
                text: text.uppercased(), font: font, kerning: GMLetterSpacing.label * GMFontSize.xsmall,
                tabular: false, truncate: false, line: line, tone: .textDim, strike: false)
        }
        self.counts = counts
    }

    /// Each group label's height in rows `room` wide (nil: as wide as it likes), laying its words out for drawing.
    /// An empty label is its padding only, like an empty block.
    @MainActor
    func labelHeights(room: CGFloat?) -> [CGFloat] {
        let padding = GMOptionListTokens.groupPaddingTop + GMOptionListTokens.groupPaddingBottom
        let inner = room.map { max(0, $0 - 2 * GMOptionListTokens.groupPaddingX) }
        return labels.map { spec in
            guard !spec.text.isEmpty else {
                spec.state.layout = nil
                return padding
            }
            let layout = spec.layout(width: inner)
            spec.state.layout = layout
            return padding + CGFloat(layout.lines.count) * spec.line.height
        }
    }

    /// The labels' and rows' tops, from the rows' heights, and the whole height, the list's padding included.
    func stack(labels labelHeights: [CGFloat], rows rowHeights: [CGFloat]) -> (
        labels: [CGFloat], rows: [CGFloat], height: CGFloat
    ) {
        var y = GMOptionListTokens.padding
        var labelTops: [CGFloat] = []
        var rowTops: [CGFloat] = []
        for (group, count) in counts.enumerated() {
            labelTops.append(y)
            y += labelHeights.indices.contains(group) ? labelHeights[group] : 0
            for _ in 0..<count where rowTops.count < rowHeights.count {
                rowTops.append(y)
                y += rowHeights[rowTops.count - 1]
            }
        }
        return (labelTops, rowTops, y + GMOptionListTokens.padding)
    }

    /// The box when the rows draw it (`placed.boxed`, a canvas with room around it for the focus ring), the rows'
    /// backgrounds (the picked one, then the one under the pointer) and the group labels.
    @MainActor
    func draw(
        selected: Int?, hovered: Int?, focused: Bool, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        let spread = placed.boxed ? GMInputTokens.focusRing : 0
        let inset = placed.boxed ? Self.border : 0
        if placed.boxed {
            Self.drawBox(
                box: CGRect(origin: .zero, size: size).insetBy(dx: spread, dy: spread), fill: .panel, focused: focused,
                palette: palette, in: cg)
        }
        let origin = placed.origin
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let shift = CGSize(width: origin.x - pixel(origin.x), height: origin.y - pixel(origin.y))
        // The rows' tops are in the rows' own space; the canvas starts `spread` above and left of it.
        let down = shift.height + spread
        let left = shift.width + spread + inset + GMOptionListTokens.padding
        let width = max(0, size.width - 2 * (spread + inset + GMOptionListTokens.padding))
        let radius = GMRadius.segment
        for index in placed.rowTops.indices where placed.rowHeights.indices.contains(index) {
            // `.option.selected` comes after `.option:hover`, so the pick's color wins.
            let fill: GMColorToken? =
                index == selected ? (focused ? .selected : .selectedInactive) : index == hovered ? .hover : nil
            guard let fill else {
                continue
            }
            let row = CGRect(
                x: left, y: down + placed.rowTops[index], width: width, height: placed.rowHeights[index])
            cg.addPath(CGPath(roundedRect: row, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(fill))
            cg.fillPath()
        }
        for group in labels.indices where placed.labelTops.indices.contains(group) {
            guard let layout = labels[group].state.layout else {
                continue
            }
            let top = down + placed.labelTops[group] + GMOptionListTokens.groupPaddingTop
            cg.saveGState()
            cg.translateBy(x: left + GMOptionListTokens.groupPaddingX, y: top)
            NTextEngine.draw(
                layout, line: labels[group].line, color: palette.cgColor(.textDim), strike: nil, scale: scale, in: cg,
                phase: top)
            cg.restoreGState()
        }
    }

    /// The box: its color in a rounded border, accent with a soft ring while it has the keyboard's focus (like
    /// Input.svelte's ring). `box` is where the border goes in a canvas that leaves room for the ring.
    @MainActor
    static func drawBox(box: CGRect, fill: GMColorToken, focused: Bool, palette: Palette, in cg: CGContext) {
        let radius = GMRadius.control
        if focused {
            let ring = palette.cgColor(.accent)
            let spread = GMInputTokens.focusRing
            cg.addPath(
                CGPath(
                    roundedRect: box.insetBy(dx: -spread, dy: -spread), cornerWidth: radius + spread,
                    cornerHeight: radius + spread, transform: nil))
            cg.setFillColor(ring.copy(alpha: ring.alpha * NInputLook.ringShare) ?? ring)
            cg.fillPath()
        }
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(fill))
        cg.fillPath()
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: border, dy: border), cornerWidth: radius - border,
                cornerHeight: radius - border, transform: nil))
        cg.setFillColor(palette.cgColor(focused ? .accent : .borderStrong))
        cg.fillPath(using: .evenOdd)
    }
}

/// Where the rows were placed: the labels' and rows' tops (in the rows' own space) and the rows' heights.
final class NOptionListPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    /// The rows draw the box too (the list fits, no scroll view).
    var boxed = false
    var labelTops: [CGFloat] = []
    var rowTops: [CGFloat] = []
    var rowHeights: [CGFloat] = []

    /// The option row under `y`, if any (a group label belongs to none).
    func index(at y: CGFloat) -> Int? {
        rowTops.indices.first { y >= rowTops[$0] && y < rowTops[$0] + rowHeights[$0] }
    }
}

/// Turns an option list into a scroll view, once: its rows found they are taller than the box. The flag is set on
/// the next turn of the main queue, as a layout cannot change state while it runs.
struct NOptionListOverflow: @unchecked Sendable {
    let scrolls: Binding<Bool>

    func report() {
        DispatchQueue.main.async { MainActor.assumeIsolated { scrolls.wrappedValue = true } }
    }
}

/// The rows: the canvas first, then one subview per option, each as wide as the room and as tall as its views and
/// padding. `overflow` set means the rows are the whole list (`boxed`): the box's set height, border and canvas are
/// theirs too, one layout and one canvas while the list fits; it hears when they do not.
struct NOptionListRows: Layout {
    let look: NOptionListLook
    let overflow: NOptionListOverflow?

    private var inset: CGFloat { overflow == nil ? 0 : NOptionListLook.border }

    struct Cache {
        var room: CGFloat??
        var heights: [CGFloat] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func heights(_ subviews: Subviews, room: CGFloat?, cache: inout Cache) -> [CGFloat] {
        if let known = cache.room, known == room {
            return cache.heights
        }
        let offer = ProposedViewSize(width: room, height: nil)
        let heights = subviews.dropFirst().map { $0.sizeThatFits(offer).height }
        cache.room = .some(room)
        cache.heights = heights
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let padding = GMOptionListTokens.padding
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let room = width.map { max(0, $0 - 2 * (inset + padding)) }
        let rows = heights(subviews, room: room, cache: &cache)
        let labels = MainActor.assumeIsolated { look.labelHeights(room: room) }
        let height = overflow == nil ? look.stack(labels: labels, rows: rows).height : GMOptionListTokens.height
        if let width {
            return CGSize(width: width, height: height)
        }
        let options = subviews.dropFirst().map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let words = MainActor.assumeIsolated {
            look.labels.map { NTextMetrics.width(of: $0.text, font: $0.font, kerning: $0.kerning) }.max() ?? 0
        }
        return CGSize(
            width: max(options, words + 2 * GMOptionListTokens.groupPaddingX) + 2 * (inset + padding), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let room = max(0, bounds.width - 2 * (inset + GMOptionListTokens.padding))
        let rows = heights(subviews, room: room, cache: &cache)
        let labels = MainActor.assumeIsolated { look.labelHeights(room: room) }
        let tops = look.stack(labels: labels, rows: rows)
        if let overflow, tops.height > bounds.height - 2 * inset + 0.5 {
            overflow.report()
        }
        look.placed.origin = bounds.origin
        look.placed.boxed = overflow != nil
        look.placed.labelTops = tops.labels.map { $0 + inset }
        look.placed.rowTops = tops.rows.map { $0 + inset }
        look.placed.rowHeights = rows
        // A boxed canvas reaches past the box by the focus ring's width, all round.
        let spread = overflow == nil ? 0 : GMInputTokens.focusRing
        subviews.first?.place(
            at: CGPoint(x: bounds.minX - spread, y: bounds.minY - spread), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width + 2 * spread, height: bounds.height + 2 * spread))
        for (index, top) in look.placed.rowTops.enumerated() where index + 1 < subviews.count {
            subviews[index + 1].place(
                at: CGPoint(x: bounds.minX + inset + GMOptionListTokens.padding, y: bounds.minY + top),
                anchor: .topLeading, proposal: ProposedViewSize(width: room, height: rows[index]))
        }
    }
}

/// The box around the scroll view, once the rows do not fit: a set height (border included), as wide as the room on
/// offer; its canvas under the content, with room around it for the focus ring, and the content inside the border.
/// It reads the keyboard's focus from the list (`isFocused`).
struct NOptionListBox<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        NOptionListFrame {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let spread = GMInputTokens.focusRing
                    context.withCGContext { cg in
                        NOptionListLook.drawBox(
                            box: CGRect(origin: .zero, size: size).insetBy(dx: spread, dy: spread),
                            fill: .panel, focused: context.environment.isFocused, palette: palette, in: cg)
                    }
                }
            }
            content
        }
    }
}

private struct NOptionListFrame: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width =
            proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? (subviews.last.map { $0.sizeThatFits(.unspecified).width } ?? 0) + 2 * NOptionListLook.border
        return CGSize(width: width, height: GMOptionListTokens.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spread = GMInputTokens.focusRing
        let border = NOptionListLook.border
        subviews.first?.place(
            at: CGPoint(x: bounds.minX - spread, y: bounds.minY - spread), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width + 2 * spread, height: bounds.height + 2 * spread))
        if subviews.count > 1 {
            subviews[1].place(
                at: CGPoint(x: bounds.minX + border, y: bounds.minY + border), anchor: .topLeading,
                proposal: ProposedViewSize(
                    width: max(0, bounds.width - 2 * border), height: max(0, bounds.height - 2 * border)))
        }
    }
}
