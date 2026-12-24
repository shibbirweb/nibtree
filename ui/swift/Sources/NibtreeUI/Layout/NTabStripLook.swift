import NibtreeTokens
import SwiftUI

/// A tab strip's sizes and drawing, worked out from its props as TabStrip.svelte's classes do.
struct NTabStripLook: Equatable, Sendable {
    /// The strip's `border-bottom: 1px solid`.
    nonisolated static let line: CGFloat = 1

    let layout: NEditorTabLayout
    let look: NEditorTabLookStyle

    var rounded: Bool { look == .rounded }

    /// The room inside the bottom line.
    var space: NTabStripPlan.Space {
        var space = NTabStripPlan.Space(
            height: GMTabStripTokens.height - Self.line, wraps: layout == .wrap, centers: layout == .single)
        if rounded {
            space.gap = GMTabStripTokens.roundedGap
            space.rowGap = GMTabStripTokens.roundedGap
            space.paddingX = GMTabStripTokens.roundedPaddingX
            if layout == .wrap {
                space.rowGap = GMTabStripTokens.roundedRowGap
                space.paddingY = GMTabStripTokens.roundedWrapPaddingY
            }
        }
        return space
    }

    /// The close button in a tab's box, where a press never starts a drag.
    func close(in tab: CGRect) -> CGRect {
        let side = GMTabStripTokens.closeSize
        return CGRect(
            x: tab.maxX - NEditorTabLook.border - GMSpace.s2 - side, y: tab.midY - side / 2, width: side, height: side)
    }

    /// The strip's color and the line under it.
    @MainActor
    func draw(size: CGSize, palette: Palette, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(rounded ? .editorBg : .panelAlt))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: 0, y: size.height - Self.line, width: size.width, height: Self.line))
    }
}

/// The strip inside its bottom line, which cuts off scrolled tabs and a dragged tab's shadow.
struct NTabStripInside: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: max(0, rect.height - NTabStripLook.line)))
    }
}

/// What a child of the strip's layout is; anything else follows the tabs.
enum NTabStripPart: LayoutValueKey, Sendable {
    case tab, newTab, trailing
    /// The dragged tab, over all the others and not one of them.
    case lifted

    static let defaultValue = NTabStripPart.trailing
}

/// Places the tabs, the + button and what follows them, scrolled as far as the strip's core says.
struct NTabStripLayout: Layout {
    let look: NTabStripLook
    let core: NTabStripCore
    /// The tabs' ids in the order they are shown.
    let ids: [String]
    let active: String?
    /// Counts the scrolls, so that each one places the tabs again.
    let scrolls: Int

    private func plan(_ subviews: [LayoutSubview], width: CGFloat?) -> NTabStripPlan {
        let space = look.space
        let wraps = look.layout == .wrap
        let offer = ProposedViewSize(
            width: wraps ? width.map { max(0, $0 - 2 * space.paddingX) } : nil, height: wraps ? nil : space.height)
        let items = subviews.map { subview -> NTabStripPlan.Item in
            switch subview[NTabStripPart.self] {
            case .tab:
                return NTabStripPlan.Item(
                    size: subview.sizeThatFits(offer), shrinks: look.layout == .single, centers: look.rounded)
            case .newTab:
                return NTabStripPlan.Item(
                    size: subview.sizeThatFits(.unspecified), margin: GMNewTabTokens.margin, centers: true)
            case .trailing, .lifted:
                let align = subview[NStackAlignSelf.self]
                let centers = align.map { $0 == .center } ?? look.rounded
                var size = subview.sizeThatFits(ProposedViewSize(width: nil, height: centers ? nil : offer.height))
                if let exact = subview[NExactWidth.self], exact <= size.width {
                    size.width = exact
                }
                return NTabStripPlan.Item(size: size, grows: subview[NStackGrows.self], centers: centers)
            }
        }
        return NTabStripPlan(items, in: space, width: width)
    }

    private func inStrip(_ subviews: Subviews) -> [LayoutSubview] {
        subviews.filter { $0[NTabStripPart.self] != .lifted }
    }

    /// As wide as offered, like a CSS block; its content's width when nothing is.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        if let width, look.layout != .wrap {
            return CGSize(width: width, height: GMTabStripTokens.height)
        }
        let plan = plan(inStrip(subviews), width: width)
        return CGSize(width: width ?? plan.width, height: plan.height + NTabStripLook.line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews where subview[NTabStripPart.self] == .lifted {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
        let subviews = inStrip(subviews)
        let plan = plan(subviews, width: bounds.width)
        let boxes = zip(subviews, plan.frames).filter { $0.0[NTabStripPart.self] == .tab }.map { $0.1 }
        core.placed(
            ids: ids, boxes: boxes, width: bounds.width, content: plan.width, active: active,
            scrolls: look.layout == .scroll)
        for (subview, frame) in zip(subviews, plan.frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX - core.offset, y: bounds.minY + frame.minY),
                anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }
}
