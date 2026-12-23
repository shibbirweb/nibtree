import NibtreeTokens
import SwiftUI

/// The header on top and the list under it. The table takes the room on offer; the list all that is left of it, or
/// (`fills` off) its own height.
struct NDataTableFrame: Layout {
    let look: NDataTableLook
    let fills: Bool
    let placed: NTablePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = { (length: CGFloat?) in length.flatMap { $0.isFinite ? $0 : nil } }
        let width = offered(proposal.width) ?? look.leastWidth
        if let height = offered(proposal.height) {
            return CGSize(width: width, height: height)
        }
        let list = subviews.last?.sizeThatFits(ProposedViewSize(width: width, height: nil)).height ?? 0
        return CGSize(width: width, height: GMDataTableTokens.headerHeight + list)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placed.origin = bounds.origin
        let top = GMDataTableTokens.headerHeight
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: top))
        guard subviews.count > 1, let list = subviews.last else {
            return
        }
        let room = ProposedViewSize(width: bounds.width, height: max(0, bounds.height - top))
        list.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY + top), anchor: .topLeading,
            proposal: fills ? room : ProposedViewSize(width: bounds.width, height: list.sizeThatFits(room).height))
    }
}

/// The header's canvas.
struct NDataTableHeader: View {
    let look: NDataTableLook
    let placed: NTablePlaced

    var body: some View {
        let (look, placed) = (look, placed)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.drawHeader(size: size, origin: placed.origin, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(look.columns.map(\.label).joined(separator: ", "))
        .accessibilityAddTraits(.isHeader)
    }
}

/// What a view in a data table's row is: the canvas under the row, its lead, or a column's cell.
struct NDataPart: LayoutValueKey {
    static let defaultValue = Kind.face

    enum Kind: Equatable, Sendable {
        case face, lead
        case cell(Int)
    }
}

/// A row: the canvas over all of it, the lead at its start and each cell in its column.
struct NDataRowLayout: Layout {
    let look: NDataTableLook
    let placed: NTablePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? look.leastWidth
        return CGSize(width: width, height: look.rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placed.origin = bounds.origin
        let tracks = subviews.count > 1 ? look.rowTracks(width: bounds.width) : []
        for subview in subviews {
            let (left, width): (CGFloat, CGFloat) =
                switch subview[NDataPart.self] {
                case .face: (0, bounds.width)
                case .lead: (0, look.leadWidth)
                case .cell(let column): (tracks[column].left, tracks[column].width)
                }
            subview.place(
                at: CGPoint(x: bounds.minX + left, y: bounds.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: width, height: bounds.height))
        }
    }
}

/// A cell's views in its column's box: side by side with a gap and centered in a `fill` column (a flex box), one after
/// the other on the words' baseline in a named one (a line of text). Words never wrap: a view that would is cut off.
struct NDataCellLayout: Layout {
    let padding: CGFloat
    let fill: Bool
    /// The line box of the column's own words.
    let line: NLineBox

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? padding, height: proposal.height ?? line.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let room = max(0, bounds.width - padding)
        let start = bounds.minX + padding
        if fill {
            placeCentered(subviews, from: start, room: room, in: bounds)
        } else {
            placeOnLine(subviews, from: start, room: room, in: bounds)
        }
    }

    private func placeCentered(_ subviews: Subviews, from start: CGFloat, room: CGFloat, in bounds: CGRect) {
        let gaps = CGFloat(max(0, subviews.count - 1)) * GMSpace.s2
        let sizes = NTableColumns.fit(
            subviews.map { NTableRows.natural($0) }, grows: subviews.map { $0[NStackGrows.self] },
            room: max(0, room - gaps)
        ) { index, width in Self.fitted(subviews[index], width: width) }
        var x = start
        for (subview, size) in zip(subviews, sizes) {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY + (bounds.height - size.height) / 2), anchor: .topLeading,
                proposal: ProposedViewSize(size))
            x += size.width + GMSpace.s2
        }
    }

    private func placeOnLine(_ subviews: Subviews, from start: CGFloat, room: CGFloat, in bounds: CGRect) {
        var used: CGFloat = 0
        var ascent = line.baseline
        var descent = line.height - line.baseline
        var parts: [(size: CGSize, x: CGFloat, baseline: CGFloat?)] = []
        for subview in subviews {
            let size = Self.fitted(subview, width: max(0, room - used))
            let baseline = subview.dimensions(in: ProposedViewSize(size))[explicit: VerticalAlignment.firstTextBaseline]
            if let baseline {
                ascent = max(ascent, baseline)
                descent = max(descent, size.height - baseline)
            }
            parts.append((size, start + used, baseline))
            used += size.width
        }
        let top = bounds.minY + (bounds.height - ascent - descent) / 2
        for (subview, part) in zip(subviews, parts) {
            let y = part.baseline.map { top + ascent - $0 } ?? bounds.minY + (bounds.height - part.size.height) / 2
            subview.place(at: CGPoint(x: part.x, y: y), anchor: .topLeading, proposal: ProposedViewSize(part.size))
        }
    }

    /// A view's own size, or the one it takes in `width` points when it is wider and can shorten without wrapping.
    private static func fitted(_ subview: LayoutSubview, width: CGFloat) -> CGSize {
        let natural = NTableRows.natural(subview)
        guard natural.width > width else {
            return natural
        }
        let offered = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return offered.height > natural.height + 0.5 ? natural : offered
    }
}

/// One row: its color and plain words in a canvas, with its lead and its cells' views on top. It alone watches whether
/// the pointer is over it.
struct NDataTableRow<Lead: View, Cells: View>: View {
    let look: NDataTableLook
    /// Each column's words, or none when `cells` draws them.
    let texts: [String]
    let strong: Bool
    let selected: Bool
    let lead: Lead
    let cells: Cells
    @State private var hovering = false

    init(
        look: NDataTableLook, texts: [String], strong: Bool, selected: Bool, @ViewBuilder lead: () -> Lead,
        @ViewBuilder cells: () -> Cells
    ) {
        self.look = look
        self.texts = texts
        self.strong = strong
        self.selected = selected
        self.lead = lead()
        self.cells = cells()
    }

    var body: some View {
        let (look, texts, strong, selected, hovering) = (look, texts, strong, selected, hovering)
        let placed = NTablePlaced()
        let row = NDataRowLayout(look: look, placed: placed) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let chosen: GMColorToken = context.environment.nibtreeListActive ? .selected : .selectedInactive
                    context.withCGContext { cg in
                        look.drawRow(
                            texts, fill: selected ? chosen : hovering ? .hover : .panel, strong: strong, size: size,
                            origin: placed.origin, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            .layoutValue(key: NDataPart.self, value: .face)
            lead
            cells
        }
        .onHover { self.hovering = $0 }
        let spoken = NDataRowSpoken(texts: texts, selected: selected)
        // Plain words have nothing inside that needs the row's color.
        if look.leads || texts.isEmpty {
            row.modifier(NDataRowColor(selected: selected, hovering: hovering)).modifier(spoken)
        } else {
            row.modifier(spoken)
        }
    }
}

/// Tells the views in a row its color (the web's `--row-bg`), which ref labels mix into theirs.
private struct NDataRowColor: ViewModifier {
    let selected: Bool
    let hovering: Bool
    @Environment(\.nibtreeListActive) private var active

    func body(content: Content) -> some View {
        let chosen: GMColorToken = active ? .selected : .selectedInactive
        content.environment(\.nibtreeRowBackground, selected ? chosen : hovering ? .hover : .panel)
    }
}

/// A row reads as its cells' words, selected when chosen.
private struct NDataRowSpoken: ViewModifier {
    let texts: [String]
    let selected: Bool

    func body(content: Content) -> some View {
        if texts.isEmpty {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(texts.filter { !$0.isEmpty }.joined(separator: ", "))
                .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}
