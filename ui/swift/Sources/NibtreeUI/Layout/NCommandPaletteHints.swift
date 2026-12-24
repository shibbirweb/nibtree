import NibtreeTokens
import SwiftUI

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
