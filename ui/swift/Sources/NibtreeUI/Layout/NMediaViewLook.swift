import NibtreeTokens
import SwiftUI

/// A media view's sizes, from MediaView.svelte's rules.
enum NMediaViewLook {
    /// The CSS `border-bottom: 1px solid` under the bar.
    static let line: CGFloat = 1
    static let padding = GMMediaViewTokens.padding

    /// The bar's padding, with the line under it as a CSS border adds to the box.
    static let barInsets = EdgeInsets(
        top: GMMediaViewTokens.barPaddingY, leading: GMMediaViewTokens.barPaddingX,
        bottom: GMMediaViewTokens.barPaddingY + line, trailing: GMMediaViewTokens.barPaddingX)

    /// The bar over the file.
    static var column: NStackLayout {
        NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
    }

    /// Any other file: its icon, name, details and actions in the middle.
    static var card: NStackLayout {
        NStackLayout(
            axis: .vertical, spacing: GMMediaViewTokens.infoGap, align: .center, justify: .center,
            insets: EdgeInsets(top: padding, leading: padding, bottom: padding, trailing: padding), fills: true)
    }

    /// The zoom that fits an image in the room under the bar; the canvas's padding stays around it.
    static func fitted(_ natural: CGSize, room: CGSize, barHeight: CGFloat) -> Double {
        NZoom.fit(
            natural, box: CGSize(width: room.width - 2 * padding, height: room.height - barHeight - 2 * padding))
    }

    /// The room a view with an image takes: what is offered, else the bar and the image at its zoom. An image that
    /// fits the view fits the width on offer.
    static func room(
        _ natural: CGSize, zoom: Double?, barHeight: CGFloat, width: CGFloat?, height: CGFloat?
    ) -> CGSize {
        let across = CGSize(width: width.map { $0 - 2 * padding } ?? .infinity, height: .infinity)
        let drawn = NImageCanvasLook.drawn(natural, scale: zoom ?? NZoom.fit(natural, box: across))
        return CGSize(
            width: width ?? drawn.width + 2 * padding, height: height ?? barHeight + drawn.height + 2 * padding)
    }
}

/// A view with an image: its one child, which measures the room, gets all of it.
struct NMediaRoom: Layout {
    let natural: CGSize
    let zoom: Double?
    let barHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        NMediaViewLook.room(
            natural, zoom: zoom, barHeight: barHeight, width: proposal.width.flatMap { $0.isFinite ? $0 : nil },
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil })
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// Set on the bar's info: it and what follows it stand at the end of its line (`margin-left: auto`), and its words wrap
/// in a bar too narrow for them.
struct NMediaBarEnd: LayoutValueKey {
    static let defaultValue = false
}

/// The bar's box: its face (the first subview) under all of it, then its items in a row that wraps onto more lines,
/// each centered on its line.
struct NMediaBar: Layout {
    private func room(_ width: CGFloat?) -> CGFloat {
        guard let width, width.isFinite else {
            return .infinity
        }
        return max(0, width - NMediaViewLook.barInsets.leading - NMediaViewLook.barInsets.trailing)
    }

    private func sizes(_ items: Subviews.SubSequence, room: CGFloat) -> [CGSize] {
        items.map { item in
            let size = item.sizeThatFits(.unspecified)
            guard item[NMediaBarEnd.self], size.width > room else {
                return size
            }
            let wrapped = item.sizeThatFits(ProposedViewSize(width: room, height: nil))
            return CGSize(width: room, height: wrapped.height)
        }
    }

    private func height(_ line: Range<Int>, _ sizes: [CGSize]) -> CGFloat {
        sizes[line].map(\.height).max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (insets, gap) = (NMediaViewLook.barInsets, GMMediaViewTokens.barGapX)
        let room = room(proposal.width)
        let sizes = sizes(subviews.dropFirst(), room: room)
        let widths = sizes.map(\.width)
        let lines = NFlowLines.lines(widths, gap: gap, room: room)
        let content = lines.reduce(0) { $0 + height($1, sizes) }
            + GMMediaViewTokens.barGapY * CGFloat(max(0, lines.count - 1))
        let longest = lines.map { NFlowLines.length($0, widths, gap: gap) }.max() ?? 0
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(
            width: offered ?? longest + insets.leading + insets.trailing,
            height: max(GMMediaViewTokens.barMinHeight, content + insets.top + insets.bottom))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        let (insets, gap) = (NMediaViewLook.barInsets, GMMediaViewTokens.barGapX)
        let room = room(bounds.width)
        let items = Array(subviews.dropFirst())
        let sizes = sizes(subviews.dropFirst(), room: room)
        let widths = sizes.map(\.width)
        let lines = NFlowLines.lines(widths, gap: gap, room: room)
        let content = lines.reduce(0) { $0 + height($1, sizes) }
            + GMMediaViewTokens.barGapY * CGFloat(max(0, lines.count - 1))
        // `align-content: normal` shares the height left over between the lines.
        let extra = max(0, bounds.height - insets.top - insets.bottom - content) / CGFloat(max(1, lines.count))
        var y = bounds.minY + insets.top
        for line in lines {
            let lineHeight = height(line, sizes) + extra
            var x = bounds.minX + insets.leading
            for index in line {
                if items[index][NMediaBarEnd.self] {
                    x += max(0, room - NFlowLines.length(line, widths, gap: gap))
                }
                items[index].place(
                    at: CGPoint(x: x, y: y + lineHeight / 2), anchor: .leading,
                    proposal: ProposedViewSize(sizes[index]))
                x += widths[index] + gap
            }
            y += lineHeight + GMMediaViewTokens.barGapY
        }
    }
}

/// The bar's fill and the line under it.
struct NMediaBarFace: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let line = NMediaViewLook.line
                context.withCGContext { cg in
                    cg.setFillColor(palette.cgColor(.panel))
                    cg.fill(CGRect(origin: .zero, size: size))
                    cg.setFillColor(palette.cgColor(.border))
                    cg.fill(CGRect(x: 0, y: size.height - line, width: size.width, height: line))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The words in the file's place, at the top; `fills` when they are all of the view.
struct NMediaMessage: View {
    let text: String
    var fills = false

    var body: some View {
        let padding = NMediaViewLook.padding
        let box = NStackLayout(
            axis: .vertical, spacing: 0, align: .stretch, justify: .start,
            insets: EdgeInsets(top: padding, leading: padding, bottom: padding, trailing: padding), fills: fills)
        box {
            NText(text, tone: .dim, size: .small, selectable: true)
        }
    }
}
