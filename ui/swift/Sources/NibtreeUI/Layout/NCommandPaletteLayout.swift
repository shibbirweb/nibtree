import NibtreeTokens
import SwiftUI

/// What a view in the popup's layout is; each view of a slot carries the slot.
enum NCommandPalettePart: LayoutValueKey {
    case backdrop, face, head, scopes, start, query, end, replace, section, row, scroller, results, footer

    static let defaultValue = NCommandPalettePart.face
}

/// Where the popup's layout put what its canvas draws, from the popup's corner.
struct NCommandPalettePlaces {
    /// The tops of the lines between the popup's parts.
    var lines: [CGFloat] = []
    var icon = CGPoint.zero
    var query = CGRect.zero
    var status = CGRect.zero
    /// The box of an empty list's message.
    var message: CGRect?
}

final class NCommandPalettePlaced: @unchecked Sendable {
    /// The popup's corner, fractions kept.
    var origin = CGPoint.zero
    var places = NCommandPalettePlaces()
}

/// The whole room on offer as one layout: the backdrop over all of it, and the popup centered at its place. In the popup
/// the title bar, the scopes, the field, the replace row, the list and the hints, each as wide as it and with no room at
/// all without views. `overflow` hears when the rows need a scroll view.
struct NCommandPalettePopup: Layout {
    let look: NCommandPaletteLook
    /// The caller draws the list, in `results`.
    let ownList: Bool
    let placed: NCommandPalettePlaced
    let overflow: NOptionListOverflow?

    private static let away: CGFloat = -100_000

    /// A slot's views and the box their own layout fills.
    fileprivate struct Slot {
        let views: Range<Int>
        let box: CGRect
        /// Nil for the hints.
        let row: NStackLayout?
    }

    struct Cache {
        fileprivate var room: CGSize?
        fileprivate var slots: [Slot] = []
        fileprivate var boxes: [(view: Int, box: CGRect)] = []
        fileprivate var places = NCommandPalettePlaces()
        fileprivate var height: CGFloat = 0
        fileprivate var overflows = false
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    /// The views of a slot, or nil when they take no room.
    private func views(_ part: NCommandPalettePart, _ subviews: Subviews) -> Range<Int>? {
        let all = subviews.indices.filter { subviews[$0][NCommandPalettePart.self] == part }
        guard let first = all.first, let last = all.last,
            all.contains(where: { subviews[$0].sizeThatFits(.unspecified).width > 0 })
        else {
            return nil
        }
        return first..<last + 1
    }

    private func size(_ row: NStackLayout, _ views: Range<Int>, _ subviews: Subviews, width: CGFloat?) -> CGSize {
        let slot = subviews[views]
        var cache = row.makeCache(subviews: slot)
        return row.sizeThatFits(
            proposal: ProposedViewSize(width: width, height: nil), subviews: slot, cache: &cache)
    }

    private func measure(_ room: CGSize, _ subviews: Subviews, _ cache: inout Cache) {
        guard cache.room != room else {
            return
        }
        cache = Cache()
        cache.room = room
        let border = NCommandPaletteLook.border
        let inner = max(0, look.width(in: room) - 2 * border)
        var y = border
        func bar(_ part: NCommandPalettePart, _ row: NStackLayout, line: Bool = true) {
            guard let views = views(part, subviews) else {
                return
            }
            let height = size(row, views, subviews, width: inner).height
            let box = CGRect(x: border, y: y, width: inner, height: height)
            cache.slots.append(Slot(views: views, box: box, row: row))
            y += height
            if line {
                cache.places.lines.append(y - border)
            }
        }
        bar(.head, NCommandPaletteLook.headRow)
        bar(.scopes, NCommandPaletteLook.scopesRow)
        field(CGRect(x: border, y: y, width: inner, height: look.fieldHeight), subviews, &cache)
        y += look.fieldHeight
        cache.places.lines.append(y - border)
        bar(.replace, look.replaceRow)
        bar(.results, NCommandPaletteLook.listColumn, line: false)
        if !ownList {
            y += list(CGRect(x: border, y: y, width: inner, height: room.height), subviews, &cache)
        }
        if let views = views(.footer, subviews) {
            var none: () = ()
            let height = NCommandPaletteHints().sizeThatFits(
                proposal: ProposedViewSize(width: inner, height: nil), subviews: subviews[views], cache: &none
            ).height
            cache.places.lines.append(y)
            cache.slots.append(
                Slot(views: views, box: CGRect(x: border, y: y, width: inner, height: height), row: nil))
            y += height
        }
        cache.height = y + border
    }

    /// The caller's views at both ends, the icon, the status, and what is typed in the room they leave.
    private func field(_ box: CGRect, _ subviews: Subviews, _ cache: inout Cache) {
        let insets = look.fieldInsets
        let gap = GMSpace.s4
        let row = NStackLayout(axis: .horizontal, spacing: gap, align: .center, justify: .start)
        let middle = box.minY + (box.height - insets.bottom) / 2
        var left = box.minX + insets.leading
        var right = box.maxX - insets.trailing
        let most = max(0, right - left) * NCommandPaletteLook.statusShare
        if let views = views(.start, subviews) {
            let size = size(row, views, subviews, width: nil)
            let corner = CGPoint(x: left, y: middle - size.height / 2)
            cache.slots.append(Slot(views: views, box: CGRect(origin: corner, size: size), row: row))
            left += size.width + gap
        }
        let icon = NCommandPaletteLook.iconSize.points
        cache.places.icon = CGPoint(x: left, y: middle - icon / 2)
        left += icon + gap
        if let views = views(.end, subviews) {
            let size = size(row, views, subviews, width: nil)
            let corner = CGPoint(x: right - size.width, y: middle - size.height / 2)
            cache.slots.append(Slot(views: views, box: CGRect(origin: corner, size: size), row: row))
            right -= size.width + gap
        }
        if let status = look.status {
            let natural = MainActor.assumeIsolated { status.layout(width: nil).width }
            let width = min(natural, most, max(0, right - left - gap))
            cache.places.status = CGRect(
                x: right - width, y: middle - status.line.height / 2, width: width, height: status.line.height)
            right -= width + gap
        }
        let padding = NCommandPaletteLook.inputPadding
        let query = CGRect(
            x: left + padding, y: middle - look.line.height / 2, width: max(0, right - left - 2 * padding),
            height: look.line.height)
        cache.places.query = query
        if let input = subviews.indices.first(where: { subviews[$0][NCommandPalettePart.self] == .query }) {
            cache.boxes.append((input, query))
        }
    }

    /// The rows under each other, or their scroll view, or the room of the message; returns the list's height. The
    /// box's height is the room's.
    private func list(_ box: CGRect, _ subviews: Subviews, _ cache: inout Cache) -> CGFloat {
        let (padding, line) = (GMCommandPaletteTokens.listPadding, GMCommandPaletteTokens.rowHeight)
        let cap = look.listCap(in: CGSize(width: box.width, height: box.height))
        let height = min(look.listHeight, cap)
        var top = box.minY + padding
        var isList = false
        for (index, subview) in subviews.enumerated() {
            switch subview[NCommandPalettePart.self] {
            case .scroller:
                isList = true
                cache.boxes.append((index, CGRect(x: box.minX, y: box.minY, width: box.width, height: height)))
            case .section, .row:
                isList = true
                // Rows past the list's end stay out of sight until the scroll view is there.
                let left = top + line > box.minY + height + 0.5 ? Self.away : box.minX + padding
                cache.boxes.append(
                    (index, CGRect(x: left, y: top, width: box.width - 2 * padding, height: line)))
                top += line
            default:
                break
            }
        }
        if !isList {
            cache.places.message = CGRect(
                x: box.minX + padding, y: top, width: box.width - 2 * padding, height: line)
        }
        cache.overflows = look.listHeight > cap + 0.5
        return height
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        measure(bounds.size, subviews, &cache)
        let width = look.width(in: bounds.size)
        let origin = CGPoint(
            x: bounds.minX + (bounds.width - width) / 2, y: bounds.minY + look.top(in: bounds.size))
        placed.origin = origin
        placed.places = cache.places
        if cache.overflows {
            overflow?.report()
        }
        for subview in subviews {
            switch subview[NCommandPalettePart.self] {
            case .backdrop:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .face:
                // Room for the shadow around the popup.
                let reach = NPopupBox.reach
                subview.place(
                    at: CGPoint(x: origin.x - reach, y: origin.y - reach), anchor: .topLeading,
                    proposal: ProposedViewSize(width: width + 2 * reach, height: cache.height + 2 * reach))
            default:
                break
            }
        }
        for slot in cache.slots {
            let box = slot.box.offsetBy(dx: origin.x, dy: origin.y)
            let views = subviews[slot.views]
            if let row = slot.row {
                var sizes = row.makeCache(subviews: views)
                row.placeSubviews(in: box, proposal: ProposedViewSize(box.size), subviews: views, cache: &sizes)
            } else {
                var none: () = ()
                NCommandPaletteHints().placeSubviews(
                    in: box, proposal: ProposedViewSize(box.size), subviews: views, cache: &none)
            }
        }
        for (index, box) in cache.boxes {
            place(subviews[index], in: box.offsetBy(dx: origin.x, dy: origin.y))
        }
    }

    private func place(_ view: LayoutSubview, in box: CGRect) {
        guard view[NCommandPalettePart.self] == .section else {
            view.place(at: box.origin, anchor: .topLeading, proposal: ProposedViewSize(box.size))
            return
        }
        // A title stands at the end of its line.
        let room = max(0, box.width - 2 * GMCommandPaletteTokens.rowPaddingX)
        let size = view.sizeThatFits(ProposedViewSize(width: room, height: nil))
        let corner = CGPoint(
            x: box.maxX - GMCommandPaletteTokens.rowPaddingX - size.width, y: box.midY - size.height / 2)
        view.place(at: corner, anchor: .topLeading, proposal: ProposedViewSize(size))
    }
}
