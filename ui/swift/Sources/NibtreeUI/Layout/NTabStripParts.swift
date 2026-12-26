import NibtreeTokens
import SwiftUI

/// What a tab strip keeps.
struct NTabStripKept {
    let core: NTabStripCore
    let pointer: NTabStripPointer
    var drag: NTabDrag?
    var scrolls = 0
    /// Where the keyboard is, while the strip has it.
    var spot: NTabStripSpot?
}

/// The tab under the pointer during a drag. Only this view reads the pointer.
struct NTabStripLifted: View {
    let pointer: NTabStripPointer
    let size: CGSize
    let tab: NEditorTab

    var body: some View {
        tab
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .offset(x: pointer.corner.x, y: pointer.corner.y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The + after the tabs: TabStrip.svelte's `.new-tab`. `action` gets the spot under it, for its menu.
struct NTabStripNew: View {
    let label: String
    let action: (CGPoint) -> Void
    @State private var hovering = false

    init(label: String, action: @escaping (CGPoint) -> Void) {
        self.label = label
        self.action = action
    }

    var body: some View {
        let hot = hovering
        GeometryReader { place in
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        Self.draw(hovering: hot, size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { press(place) }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { press(place) }
        }
        .frame(width: GMNewTabTokens.size, height: GMNewTabTokens.size)
        .onHover { inside in
            hovering = inside
            if inside {
                NHoverHelpHost.show(label)
            } else {
                NHoverHelpHost.hide(label)
            }
        }
    }

    private func press(_ place: GeometryProxy) {
        action(NMenuPlace.point(below: place.frame(in: .global), alignEnd: false))
    }

    private static func draw(hovering: Bool, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        if hovering {
            let radius = GMNewTabTokens.radius
            cg.addPath(
                CGPath(
                    roundedRect: CGRect(origin: .zero, size: size), cornerWidth: radius, cornerHeight: radius,
                    transform: nil))
            cg.setFillColor(palette.cgColor(.hover))
            cg.fillPath()
        }
        let points = NIconSize.normal.points
        let color = palette.cgColor(hovering ? .text : .textDim)
        let key = NIconImages.Key(
            name: .plus, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        let corner = ((size.width - points) / 2 * scale).rounded() / scale
        cg.translateBy(x: corner, y: corner + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
    }
}

extension NTabStrip where Trailing == EmptyView {
    /// A strip with nothing of its own after the tabs.
    public init(
        tabs: [NEditorTabData], active: Binding<String?> = .constant(nil), label: String, focused: Bool = true,
        layout: NEditorTabLayout = .scroll, look: NEditorTabLookStyle = .flat, newLabel: String = "New tab",
        onSelect: ((String) -> Void)? = nil, doubleAction: ((String) -> Void)? = nil,
        onClose: ((String) -> Void)? = nil, onUnpin: ((String) -> Void)? = nil,
        onContextMenu: ((String, CGPoint) -> Void)? = nil, onNew: ((CGPoint) -> Void)? = nil,
        onReorder: ((Int, Int) -> Void)? = nil
    ) {
        self.init(
            tabs: tabs, active: active, label: label, focused: focused, layout: layout, look: look, newLabel: newLabel,
            onSelect: onSelect, doubleAction: doubleAction, onClose: onClose, onUnpin: onUnpin,
            onContextMenu: onContextMenu, onNew: onNew, onReorder: onReorder
        ) {
            EmptyView()
        }
    }
}
