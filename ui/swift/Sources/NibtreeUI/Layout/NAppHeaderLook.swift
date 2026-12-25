import AppKit
import NibtreeTokens
import SwiftUI

/// An app header's box and drawing, worked out from its props as AppHeader.svelte's classes do.
struct NAppHeaderLook: Sendable {
    /// The CSS `1px solid` line under the flat look.
    static let line: CGFloat = 1

    let style: NAppHeaderStyle
    let tint: NProjectTint
    let windowControls: Bool

    /// The room before the start side: past the window's own buttons when they sit in the bar.
    var leading: CGFloat {
        windowControls ? GMAppHeaderTokens.controlsInset : GMAppHeaderTokens.paddingX
    }

    /// Where the menu row starts: the web's negative margins take the bar's side padding back.
    var menuLeft: CGFloat { leading - GMAppHeaderTokens.paddingX }

    var lineHeight: CGFloat { style == .flat ? Self.line : 0 }

    /// The whole height, with a menu row `menu` points high above the bar's own, if any.
    func height(menu: CGFloat?) -> CGFloat {
        // Alone, the bar has its line inside its height; under a menu row it keeps its full height above the line.
        menu.map { $0 + GMAppHeaderTokens.height + lineHeight } ?? GMAppHeaderTokens.height
    }

    /// The middle of the bar's own row, from the top.
    func middle(menu: CGFloat?) -> CGFloat {
        menu.map { $0 + GMAppHeaderTokens.height / 2 } ?? (GMAppHeaderTokens.height - lineHeight) / 2
    }

    struct Sides: Equatable {
        let start: CGFloat
        let end: CGFloat
    }

    /// The widths of the two sides in a bar `width` wide: the end side takes what it needs, the start side the rest.
    func sides(width: CGFloat, end: CGFloat) -> Sides {
        let room = max(0, width - leading - GMAppHeaderTokens.paddingX - GMAppHeaderTokens.gap)
        let end = min(end, room)
        return Sides(start: room - end, end: end)
    }

    /// The flat look's fill, glow and line. The rounded look is see-through: the window's frame shows.
    func draw(size: CGSize, palette: Palette, in cg: CGContext) {
        guard style == .flat else {
            return
        }
        cg.setFillColor(palette.cgColor(.panel))
        cg.fill(CGRect(origin: .zero, size: size))
        let inside = CGSize(width: size.width, height: max(0, size.height - Self.line))
        NProjectGlow.draw(tint, size: inside, palette: palette, in: cg)
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: 0, y: inside.height, width: size.width, height: Self.line))
    }
}

/// Which part of the header a subview is.
enum NAppHeaderPart: LayoutValueKey {
    enum Part: Sendable {
        case face, menu, start, end
    }

    static let defaultValue = Part.face
}

/// The header's room: the width on offer, like a CSS block, or its content's in a row. The menu row on top, then the
/// start side at the left and the end side at the right, both centered in the bar's own row.
struct NAppHeaderFrame: Layout {
    let look: NAppHeaderLook

    /// The views of the menu row, one under the other, and of the end side.
    private static var menuRow: NStackLayout {
        NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start)
    }
    private static var endRow: NShrinkRow { NShrinkRow(spacing: GMAppHeaderTokens.sideGap, wraps: true) }

    /// The views of a part, which stand next to each other.
    private func views(_ part: NAppHeaderPart.Part, _ subviews: Subviews) -> Subviews {
        let all = subviews.indices.filter { subviews[$0][NAppHeaderPart.self] == part }
        return subviews[(all.first ?? 0)..<(all.last.map { $0 + 1 } ?? 0)]
    }

    private func menuSize(_ subviews: Subviews, width: CGFloat?) -> CGSize? {
        let views = views(.menu, subviews)
        guard !views.isEmpty else {
            return nil
        }
        var sizes = Self.menuRow.makeCache(subviews: views)
        return Self.menuRow.sizeThatFits(
            proposal: ProposedViewSize(width: width, height: nil), subviews: views, cache: &sizes)
    }

    private func menuHeight(_ subviews: Subviews, width: CGFloat?) -> CGFloat? {
        menuSize(subviews, width: width)?.height
    }

    private func endSize(_ subviews: Subviews, width: CGFloat?) -> CGSize {
        let views = views(.end, subviews)
        var sizes = Self.endRow.makeCache(subviews: views)
        return Self.endRow.sizeThatFits(
            proposal: ProposedViewSize(width: width, height: nil), subviews: views, cache: &sizes)
    }

    private func menuWidth(_ width: CGFloat) -> CGFloat { max(0, width - look.menuLeft) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = look.height(menu: menuHeight(subviews, width: offer.map(menuWidth)))
        if let offer {
            return CGSize(width: offer, height: height)
        }
        let start = views(.start, subviews).first?.sizeThatFits(.unspecified).width ?? 0
        let sides = start + endSize(subviews, width: nil).width
        let natural = look.leading + sides + GMAppHeaderTokens.gap + GMAppHeaderTokens.paddingX
        let menu = menuSize(subviews, width: nil)?.width ?? 0
        return CGSize(width: max(natural, look.menuLeft + menu), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rowWidth = menuWidth(bounds.width)
        let menu = menuHeight(subviews, width: rowWidth)
        let middle = bounds.minY + look.middle(menu: menu)
        let end = endSize(subviews, width: nil).width
        let sides = look.sides(width: bounds.width, end: end)
        for subview in subviews {
            switch subview[NAppHeaderPart.self] {
            case .face:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .menu, .end:
                break
            case .start:
                subview.place(
                    at: CGPoint(x: bounds.minX + look.leading, y: middle), anchor: .leading,
                    proposal: ProposedViewSize(width: sides.start, height: nil))
            }
        }
        let bar = CGRect(x: bounds.minX + look.menuLeft, y: bounds.minY, width: rowWidth, height: menu ?? 0)
        let menuViews = views(.menu, subviews)
        var menuSizes = Self.menuRow.makeCache(subviews: menuViews)
        Self.menuRow.placeSubviews(
            in: bar, proposal: ProposedViewSize(bar.size), subviews: menuViews, cache: &menuSizes)
        // Packed at the right: what does not fit goes on to the left, over the start side.
        let packed = endSize(subviews, width: sides.end)
        let corner = CGPoint(
            x: bounds.maxX - GMAppHeaderTokens.paddingX - packed.width, y: middle - packed.height / 2)
        let endViews = views(.end, subviews)
        var endSizes = Self.endRow.makeCache(subviews: endViews)
        Self.endRow.placeSubviews(
            in: CGRect(origin: corner, size: packed), proposal: ProposedViewSize(width: sides.end, height: nil),
            subviews: endViews, cache: &endSizes)
    }
}

/// Moves the window by the header's empty space, and zooms it on a double click, as macOS title bars do.
struct NAppHeaderDrag: ViewModifier {
    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1).onChanged { _ in Self.move() })
            .simultaneousGesture(TapGesture(count: 2).onEnded { Self.zoom() })
    }

    @MainActor
    private static func move() {
        guard let event = NSApp.currentEvent, event.type == .leftMouseDragged else {
            return
        }
        event.window?.performDrag(with: event)
    }

    /// What System Settings says a double click on a title bar does.
    @MainActor
    private static func zoom() {
        guard let window = NSApp.currentEvent?.window else {
            return
        }
        switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
        case "None": break
        case "Minimize": window.performMiniaturize(nil)
        default: window.performZoom(nil)
        }
    }
}
