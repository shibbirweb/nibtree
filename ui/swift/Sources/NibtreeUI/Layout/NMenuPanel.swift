import NibtreeTokens
import SwiftUI

/// One open menu, ready to draw: the whole menu or one of its submenus.
struct NMenuShown: Identifiable {
    /// The rows opened on the way to it, so another row's submenu is another menu.
    let id: [Int]
    let label: String
    let look: NMenuLook
    let lit: Int?
    /// Where it goes in the room, fractions kept.
    let box: CGRect
}

/// A menu's box and rows at its place in the room: one canvas, or a scroll view over the box when the room is too
/// short for the rows.
struct NMenuPanel: View {
    let menu: NMenuShown
    /// Device pixels per point.
    let scale: CGFloat
    let onPoint: (Int) -> Void
    let onPick: (Int) -> Void
    /// How far the rows are scrolled up, when they scroll.
    let onScroll: (CGFloat) -> Void
    let onPlace: (CGRect) -> Void

    /// The box on whole device pixels, as WebKit draws it.
    private var frame: CGRect {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let (left, top) = (pixel(menu.box.minX), pixel(menu.box.minY))
        return CGRect(x: left, y: top, width: pixel(menu.box.maxX) - left, height: pixel(menu.box.maxY) - top)
    }

    /// The room inside the border, which the rows are drawn in.
    private var inner: CGFloat { menu.box.width - 2 * NMenuLook.border }

    var body: some View {
        let frame = frame
        panel(frame)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onPlace($0) }
            .accessibilityRepresentation { spoken }
            .offset(x: frame.minX, y: frame.minY)
    }

    @ViewBuilder
    private func panel(_ frame: CGRect) -> some View {
        if menu.look.size.height > menu.box.height {
            scroller(frame)
        } else {
            whole(frame)
        }
    }

    private func whole(_ frame: CGRect) -> some View {
        let (look, lit, inner) = (menu.look, menu.lit, inner)
        let phase = CGPoint(x: menu.box.minX - frame.minX, y: menu.box.minY - frame.minY)
        let edge: CGFloat = NPopupBox.reach + NMenuLook.border
        let canvas = Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    let box = CGRect(origin: CGPoint(x: NPopupBox.reach, y: NPopupBox.reach), size: frame.size)
                    NPopupBox.draw(box, radius: GMMenuTokens.radius, palette: palette, in: cg)
                    cg.translateBy(x: edge, y: edge)
                    look.draw(lit: lit, width: inner, phase: phase, palette: palette, scale: scale, in: cg)
                }
            }
        }
        // The canvas is larger than the box by the shadow's reach, where clicks go to the views below.
        return canvas
            .contentShape(Rectangle().inset(by: NPopupBox.reach))
            .onContinuousHover { point($0, edge: edge) }
            .onTapGesture(coordinateSpace: .local) { pick($0, edge: edge) }
            .padding(-NPopupBox.reach)
            .frame(width: frame.width, height: frame.height)
    }

    private func scroller(_ frame: CGRect) -> some View {
        let (look, lit, inner) = (menu.look, menu.lit, inner)
        let border = NMenuLook.border
        let rows = Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(lit: lit, width: inner, phase: .zero, palette: palette, scale: scale, in: cg)
                }
            }
        }
        return ScrollView(.vertical) {
            rows
                .frame(width: frame.width - 2 * border, height: look.size.height - 2 * border)
                .contentShape(Rectangle())
                .onContinuousHover { point($0, edge: 0) }
                .onTapGesture(coordinateSpace: .local) { pick($0, edge: 0) }
                .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView).minY } action: { onScroll($0) }
        }
        .clipShape(RoundedRectangle(cornerRadius: GMMenuTokens.radius - border, style: .circular))
        .padding(border)
        .frame(width: frame.width, height: frame.height)
        .background { NPopupBox(radius: GMMenuTokens.radius) }
    }

    private func point(_ phase: HoverPhase, edge: CGFloat) {
        // The last row stays lit when the pointer leaves, as on the web.
        if case .active(let spot) = phase, let row = row(at: spot, edge: edge) {
            onPoint(row)
        }
    }

    private func pick(_ spot: CGPoint, edge: CGFloat) {
        if let row = row(at: spot, edge: edge) {
            onPick(row)
        }
    }

    private func row(at spot: CGPoint, edge: CGFloat) -> Int? {
        menu.look.row(at: CGPoint(x: spot.x - edge, y: spot.y - edge), width: inner)
    }

    private var spoken: some View {
        VStack {
            ForEach(menu.look.rows.indices, id: \.self) { index in
                let row = menu.look.rows[index]
                if let label = row.label {
                    Button(label.text) { onPick(index) }
                        .disabled(row.disabled)
                        .accessibilityHint(row.hint?.text ?? "")
                        .accessibilityAddTraits(row.checked == true ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(menu.label)
    }
}
