import NibtreeTokens
import SwiftUI

/// The whole room on offer: the backdrop (the first view) over all of it, and the popup centered at its place.
struct NCommandPaletteRoom: Layout {
    let look: NCommandPaletteLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else {
            return
        }
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        let width = look.width(in: bounds.size)
        let height = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        subviews[1].place(
            at: CGPoint(x: bounds.minX + (bounds.width - width) / 2, y: bounds.minY + look.top(in: bounds.size)),
            anchor: .topLeading, proposal: ProposedViewSize(width: width, height: height))
    }
}

/// Which part of the field a view is.
enum NCommandPaletteFieldPart: LayoutValueKey {
    case start, icon, query, status, end

    static let defaultValue = NCommandPaletteFieldPart.query
}

/// The field: the caller's views and the icon, what is typed in the room the others leave, the status and the caller's
/// views at the end. A part without a width takes no room and no gap.
struct NCommandPaletteField: Layout {
    let look: NCommandPaletteLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions(by: .zero).width, height: look.fieldHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let insets = look.fieldInsets
        let gap = GMSpace.s4
        let middle = bounds.minY + (bounds.height - insets.bottom) / 2
        var left = bounds.minX + insets.leading
        var right = bounds.maxX - insets.trailing
        let most = max(0, right - left) * NCommandPaletteLook.statusShare
        let views = { (part: NCommandPaletteFieldPart) -> [LayoutSubview] in
            subviews.filter { $0[NCommandPaletteFieldPart.self] == part }
        }
        for view in views(.start) + views(.icon) {
            let size = view.sizeThatFits(.unspecified)
            view.place(at: CGPoint(x: left, y: middle), anchor: .leading, proposal: ProposedViewSize(size))
            left += size.width > 0 ? size.width + gap : 0
        }
        for view in views(.end) {
            let size = view.sizeThatFits(.unspecified)
            let corner = CGPoint(x: right - size.width, y: middle)
            view.place(at: corner, anchor: .leading, proposal: ProposedViewSize(size))
            right -= size.width > 0 ? size.width + gap : 0
        }
        for view in views(.status) {
            let natural = view.sizeThatFits(.unspecified)
            let width = min(natural.width, most, max(0, right - left - gap))
            view.place(
                at: CGPoint(x: right - width, y: middle), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: natural.height))
            right -= width + gap
        }
        let padding = NCommandPaletteLook.inputPadding
        let room = ProposedViewSize(width: max(0, right - left - 2 * padding), height: nil)
        for view in views(.query) {
            view.place(at: CGPoint(x: left + padding, y: middle), anchor: .leading, proposal: room)
        }
    }
}

/// A row of the caller's views with its padding; no room at all without views.
struct NCommandPaletteBar: Layout {
    let row: NStackLayout

    func makeCache(subviews: Subviews) -> NStackLayout.Cache { row.makeCache(subviews: subviews) }

    func updateCache(_ cache: inout NStackLayout.Cache, subviews: Subviews) {
        row.updateCache(&cache, subviews: subviews)
    }

    private func isEmpty(_ subviews: Subviews) -> Bool {
        subviews.allSatisfy { $0.sizeThatFits(.unspecified).width <= 0 }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout NStackLayout.Cache) -> CGSize {
        guard !isEmpty(subviews) else {
            return CGSize(width: proposal.width ?? 0, height: 0)
        }
        return row.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout NStackLayout.Cache
    ) {
        if !isEmpty(subviews) {
            row.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
        }
    }
}

/// The key hints under the list: they go on to more lines when one is too short, like a wrapping CSS flex row. No room
/// at all without views.
struct NCommandPaletteHints: Layout {
    /// Where each view goes in `width` points of content, and how high all lines are.
    static func flow(_ sizes: [CGSize], width: CGFloat) -> (boxes: [CGRect], height: CGFloat) {
        var boxes: [CGRect] = []
        var (x, y): (CGFloat, CGFloat) = (0, 0)
        var line: [Int] = []
        var height: CGFloat = 0
        // Every view of a line is as high as the line.
        let close = { for index in line { boxes[index].size.height = height } }
        for (index, size) in sizes.enumerated() {
            if !line.isEmpty, x + size.width > width + 0.01 {
                close()
                y += height + GMCommandPaletteTokens.hintsGapY
                (x, height, line) = (0, 0, [])
            }
            boxes.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            line.append(index)
            x += size.width + GMCommandPaletteTokens.hintsGapX
            height = max(height, size.height)
        }
        close()
        return (boxes, y + height)
    }

    private func measure(_ subviews: Subviews, width: CGFloat) -> (boxes: [CGRect], height: CGFloat) {
        let room = max(0, width - 2 * GMCommandPaletteTokens.hintsPaddingX)
        let sizes = subviews.map { subview in
            let natural = subview.sizeThatFits(.unspecified)
            guard natural.width <= room else {
                return subview.sizeThatFits(ProposedViewSize(width: room, height: nil))
            }
            let exact = subview[NExactWidth.self].map { min($0, natural.width) }
            return CGSize(width: exact ?? natural.width, height: natural.height)
        }
        return Self.flow(sizes, width: room)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: .zero).width
        let content = measure(subviews, width: width).height
        guard content > 0 else {
            return CGSize(width: width, height: 0)
        }
        return CGSize(
            width: width,
            height: content + 2 * GMCommandPaletteTokens.hintsPaddingY + NCommandPaletteLook.border)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let left = bounds.minX + GMCommandPaletteTokens.hintsPaddingX
        let top = bounds.minY + NCommandPaletteLook.border + GMCommandPaletteTokens.hintsPaddingY
        for (subview, box) in zip(subviews, measure(subviews, width: bounds.width).boxes) {
            subview.place(
                at: CGPoint(x: left + box.minX, y: top + box.minY), anchor: .topLeading,
                proposal: ProposedViewSize(box.size))
        }
    }
}
