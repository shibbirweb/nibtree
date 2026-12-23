import NibtreeTokens
import SwiftUI

/// What a view in a table's layout is: a canvas behind some rows, the header of a scrolled table, or a part of a cell.
/// A cell builder may give several views; they sit side by side.
struct NTablePart: LayoutValueKey {
    static let defaultValue = Kind.other

    enum Kind: Equatable, Sendable {
        case other
        case face(Range<Int>)
        case header
        case cell(row: Int, column: Int)
    }
}

/// A table's rows, one flat layout of all their cells. While they are the whole table (`overflow` set, no scroll view)
/// it is the bordered box too, as large as the room on offer, and `overflow` hears when the rows do not fit.
struct NTableRows: Layout {
    let look: NTableLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let box = look.boxSize(proposal) { widestFill(subviews) }
        return overflow == nil ? CGSize(width: box.width, height: look.height) : box
    }

    /// The widest cell or label of a `fill` column.
    private func widestFill(_ subviews: Subviews) -> CGFloat {
        let label = MainActor.assumeIsolated { look.widestFillLabel }
        var cells: [Int: [Int: CGFloat]] = [:]
        for subview in subviews {
            guard case .cell(let row, let column) = subview[NTablePart.self], look.columns[column] == .fill else {
                continue
            }
            let before = cells[row]?[column].map { $0 + GMSpace.s3 } ?? 0
            cells[row, default: [:]][column] = before + Self.natural(subview).width
        }
        return cells.values.flatMap(\.values).reduce(label, max)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let inset = overflow == nil ? 0 : NTableLook.border
        if let overflow {
            look.placed.origin = bounds.origin
            if look.overflows(bounds.size) {
                overflow.report()
            }
        }
        let inside = bounds.insetBy(dx: inset, dy: inset)
        let tracks = look.tracks(width: inside.width)
        var index = 0
        while index < subviews.count {
            let subview = subviews[index]
            switch subview[NTablePart.self] {
            case .face(let rows):
                // The canvas of a table drawn whole is its box; one of a scrolled table covers its own rows.
                let box = overflow != nil
                    ? bounds
                    : CGRect(
                        x: inside.minX, y: inside.minY + look.top(rows.lowerBound), width: inside.width,
                        height: CGFloat(rows.count) * GMTableTokens.rowHeight)
                subview.place(at: box.origin, anchor: .topLeading, proposal: ProposedViewSize(box.size))
                index += 1
            case .header:
                subview.place(
                    at: inside.origin, anchor: .topLeading,
                    proposal: ProposedViewSize(width: inside.width, height: GMTableTokens.rowHeight))
                index += 1
            case .cell(let row, _):
                index = placeRow(
                    row, from: index, subviews, tracks: tracks,
                    at: CGPoint(x: inside.minX, y: inside.minY + look.top(row)))
            case .other:
                index += 1
            }
        }
    }

    /// One cell's views (their indices), their sizes and the cell's column.
    private struct Cell {
        let column: Int
        let views: Range<Int>
        let sizes: [CGSize]

        var height: CGFloat { sizes.map(\.height).max() ?? 0 }
    }

    /// Places a row's cells, whose views start at `first`; returns the index after them.
    private func placeRow(
        _ row: Int, from first: Int, _ subviews: Subviews, tracks: [(left: CGFloat, width: CGFloat)], at origin: CGPoint
    ) -> Int {
        var cells: [Cell] = []
        var next = first
        while next < subviews.count, case .cell(row, let column) = subviews[next][NTablePart.self] {
            let start = next
            while next < subviews.count, subviews[next][NTablePart.self] == .cell(row: row, column: column) {
                next += 1
            }
            let sizes = Self.sizes(subviews, start..<next, room: tracks[column].width)
            cells.append(Cell(column: column, views: start..<next, sizes: sizes))
        }
        // A cell taller than the row starts at its top, and the others are centered on that one (`align-items`).
        let line = max(GMTableTokens.rowHeight, cells.map(\.height).max() ?? 0)
        for cell in cells {
            var x = origin.x + tracks[cell.column].left
            for (index, size) in zip(cell.views, cell.sizes) {
                subviews[index].place(
                    at: CGPoint(x: x, y: origin.y + (line - size.height) / 2), anchor: .topLeading,
                    proposal: ProposedViewSize(size))
                x += size.width + GMSpace.s3
            }
        }
        return next
    }

    private static func sizes(_ subviews: Subviews, _ views: Range<Int>, room: CGFloat) -> [CGSize] {
        NTableColumns.fit(
            views.map { natural(subviews[$0]) }, grows: views.map { subviews[$0][NStackGrows.self] },
            room: max(0, room - CGFloat(views.count - 1) * GMSpace.s3)
        ) { index, width in
            subviews[views.lowerBound + index].sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
    }

    /// A view's own size, its exact width where SwiftUI's is rounded up.
    private static func natural(_ subview: LayoutSubview) -> CGSize {
        let size = subview.sizeThatFits(.unspecified)
        guard let exact = subview[NExactWidth.self], exact <= size.width else {
            return size
        }
        return CGSize(width: exact, height: size.height)
    }
}

/// The box around the scroll view, once the rows do not fit: the border's canvas, then the content inside it.
struct NTableFrame: Layout {
    let look: NTableLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.boxSize(proposal) { MainActor.assumeIsolated { look.widestFillLabel } }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        let border = NTableLook.border
        let room = CGSize(width: max(0, bounds.width - 2 * border), height: max(0, bounds.height - 2 * border))
        for subview in subviews.dropFirst() {
            subview.place(
                at: CGPoint(x: bounds.minX + border, y: bounds.minY + border), anchor: .topLeading,
                proposal: ProposedViewSize(room))
        }
    }
}

/// The canvas under a table's cells: the colors of `rows`, and the box and the header too when it draws the table
/// `whole`. It alone watches which row the pointer is over.
struct NTableFace: View {
    let look: NTableLook
    let core: NTableCore
    let rows: Range<Int>
    let selected: Set<Int>
    let whole: Bool

    var body: some View {
        let (look, rows, selected, whole, hovered) = (look, rows, selected, whole, core.hovered)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    if whole {
                        look.drawWhole(
                            selected: selected, hovered: hovered, size: size, palette: palette, scale: scale, in: cg)
                    } else {
                        let box = CGRect(x: 0, y: -look.top(rows.lowerBound), width: size.width, height: look.height)
                        look.drawRows(
                            rows, selected: selected, hovered: hovered, box: box, origin: .zero, palette: palette,
                            scale: scale, in: cg)
                    }
                }
            }
        }
        .layoutValue(key: NTablePart.self, value: .face(rows))
    }
}

/// The header of a scrolled table, which stays at the top of the box while the rows go under it.
struct NTableHeader: View {
    let look: NTableLook
    let scrolled: NTableScrolled

    var body: some View {
        let (look, scrolled) = (look, scrolled)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.drawHeader(
                        box: CGRect(origin: .zero, size: size), origin: .zero, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .visualEffect { content, proxy in
            let top = max(0, -proxy.frame(in: .scrollView).minY)
            scrolled.top = top
            return content.offset(y: top)
        }
        .layoutValue(key: NTablePart.self, value: .header)
    }
}

/// The border of a scrolled table.
struct NTableBorder: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in NTableLook.drawBorder(size: size, palette: palette, in: cg) }
            }
        }
    }
}
