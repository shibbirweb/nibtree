import NibtreeTokens
import SwiftUI

/// One part of a path in `NBreadcrumbs`: its name, an icon (or a file type icon) and what it is.
public struct NCrumb: Hashable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case repo, folder, file
    }

    /// The icon before the name: one of the library's, or a file type icon (nil: the plain file icon).
    public enum Lead: Hashable, Sendable {
        case icon(GMIconName)
        case file(NFileIconView?)
    }

    public let label: String
    public let lead: Lead?
    public let kind: Kind

    public init(_ label: String, icon: GMIconName? = nil, kind: Kind = .folder) {
        self.label = label
        lead = icon.map { .icon($0) }
        self.kind = kind
    }

    public init(_ label: String, fileIcon: NFileIconView?, kind: Kind = .folder) {
        self.label = label
        lead = .file(fileIcon)
        self.kind = kind
    }
}

/// A path as crumbs, like the Navigation Bar: the Swift side of ui/web `Breadcrumbs` (docs/components/Breadcrumbs.md).
/// Each part is a small button, separated by chevrons; the repository is in the accent color, the file bold; `open`
/// marks the crumb whose list is showing. When narrow, the farthest crumbs shorten first and the file name last; what
/// still does not fit goes off the left edge. `floating` and `anchored` are the bar on its own, in a box with a shadow:
/// the web places it with `position: fixed` (`at` for anchored), SwiftUI's caller with an overlay. The web's `title`
/// is SwiftUI's `.help`. For its `element` and `crumbElement()`, which the web's caller gives to the list of a crumb,
/// there is `list(_:)`. The crumbs are drawn in one canvas.
public struct NBreadcrumbs: View {
    public enum Variant: String, CaseIterable, Sendable {
        case inline, floating, anchored
    }

    private let look: NBreadcrumbsLook
    private let label: String
    private let onSelect: ((Int) -> Void)?
    private var list: (@MainActor (CGRect) -> AnyView)?
    @State private var hovered: Int?
    @State private var spot = NBreadcrumbsSpot()
    @Environment(\.nibtreeInheritedSize) private var inheritedSize

    public init(
        crumbs: [NCrumb], label: String = "Path", open: Int? = nil, variant: Variant = .inline,
        onSelect: ((Int) -> Void)? = nil
    ) {
        look = NBreadcrumbsLook(crumbs: crumbs, open: open, boxed: variant != .inline)
        self.label = label
        self.onSelect = onSelect
    }

    /// The list of the `open` crumb, an `NCrumbPopup`: `list` gets the crumb's frame for its `anchor`. It hangs from
    /// the crumb over the view with `.nibtreePopovers()`, which every window's content has once, and stays there when
    /// the bar gets narrower or moves. A press on another crumb does not count as one outside of it.
    public func list(@ViewBuilder _ list: @escaping @MainActor (CGRect) -> some View) -> Self {
        var bar = self
        bar.list = { AnyView(list($0)) }
        return bar
    }

    public var body: some View {
        bar(look.sized(inheritedSize))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [spot] in spot.rect = $0 }
            .onContinuousHover { phase in
                if case .active(let point) = phase {
                    hovered = look.placed.crumb(at: point.x)
                } else {
                    hovered = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { point in
                if let index = look.placed.crumb(at: point.x) {
                    onSelect?(index)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityChildren {
                ForEach(Array(look.crumbs.enumerated()), id: \.offset) { index, crumb in
                    Button(crumb.label) { onSelect?(index) }
                }
            }
            // Last: the row around the bar does not get it through the views for VoiceOver.
            .layoutValue(key: NShortens.self, value: true)
    }

    @ViewBuilder
    private func bar(_ look: NBreadcrumbsLook) -> some View {
        let frame = NBreadcrumbsFrame(look: look) {
            NBreadcrumbsFace(look: look, hovered: hovered)
            if let list, let open = look.open, look.crumbs.indices.contains(open) {
                NBreadcrumbsMark(spot: spot, list: list)
                    .layoutValue(key: NBreadcrumbsPart.self, value: .crumb)
            }
        }
        if look.boxed {
            frame.background { NPopupBox(radius: GMRadius.control) }
        } else {
            frame
        }
    }
}

/// Sends the open crumb's list up to the view with `.nibtreePopovers()`. Nothing to see: it lies over the crumb.
private struct NBreadcrumbsMark: View {
    let spot: NBreadcrumbsSpot
    let list: @MainActor (CGRect) -> AnyView

    var body: some View {
        let (spot, list) = (spot, list)
        let shown: @MainActor (CGRect) -> AnyView = { AnyView(list($0).environment(\.nibtreeCrumbBar, spot)) }
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .anchorPreference(key: NPopoverFloats.self, value: .bounds) { anchor in
                [NPopoverFloat(id: ObjectIdentifier(spot), anchor: anchor, look: nil, panel: shown)]
            }
    }
}

/// Every crumb and separator in one canvas: the open or hovered crumb's background, icons and names.
private struct NBreadcrumbsFace: View {
    let look: NBreadcrumbsLook
    let hovered: Int?

    var body: some View {
        let (look, hovered) = (look, hovered)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    if look.boxed {
                        // The box's border clips what overflows, like the nav's `overflow: hidden`.
                        let border = NBreadcrumbsLook.cssBorder
                        cg.clip(to: CGRect(origin: .zero, size: size).insetBy(dx: border, dy: border))
                    }
                    NBreadcrumbsPaint(look: look, hovered: hovered, size: size, palette: palette, scale: scale)
                        .draw(in: cg)
                }
            }
        }
    }
}
