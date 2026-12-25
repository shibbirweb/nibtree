import NibtreeTokens
import SwiftUI

/// An app shell's colors, worked out from its props as AppShell.svelte's classes do.
struct NAppShellLook: Sendable {
    let style: NAppShellStyle
    let tint: NProjectTint

    var rounded: Bool { style == .rounded }

    /// The window's own color behind everything: the panel color, or the frame with the project's glow.
    func drawWindow(size: CGSize, palette: Palette, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(rounded ? .frame : .panel))
        cg.fill(CGRect(origin: .zero, size: size))
        if rounded {
            NProjectGlow.draw(tint, size: size, palette: palette, in: cg)
        }
    }

    /// The middle row's lines, or its rounded panels.
    func drawPanels(_ places: NShellPlaces, palette: Palette, scale: CGFloat, in cg: CGContext) {
        // WebKit draws box edges on whole device pixels.
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        func snapped(_ box: CGRect) -> CGRect {
            let (left, top) = (snap(box.minX), snap(box.minY))
            return CGRect(x: left, y: top, width: snap(box.maxX) - left, height: snap(box.maxY) - top)
        }
        if rounded {
            for box in [places.sidebar, places.editor, places.bottom, places.right].compactMap({ $0 }) {
                let panel = snapped(box)
                let radius = min(GMAppShellTokens.panelRadius, panel.width / 2, panel.height / 2)
                cg.addPath(CGPath(roundedRect: panel, cornerWidth: radius, cornerHeight: radius, transform: nil))
            }
        } else {
            for panel in [NShellPanel.sidebar, .bottom, .right] {
                if let line = places.line(of: panel) {
                    cg.addRect(snapped(line))
                }
            }
        }
        cg.setFillColor(palette.cgColor(rounded ? .panel : .borderStrong))
        cg.fillPath()
    }
}

/// What the shell's layout placed last, for its canvas and its handles (a reference, so writing it does not redraw).
final class NAppShellMeasure: @unchecked Sendable {
    var places = NShellPlaces()
}

/// What each subview of an app shell is.
enum NAppShellPart: Hashable, Sendable {
    /// The canvas behind the whole window, and the one of the panels behind the middle row.
    case window, panels
    case header, banners, leftBar, editor, rightBar, statusBar
    case panel(NShellPanel)
    case handle(NShellPanel)
}

struct NAppShellPartKey: LayoutValueKey {
    static let defaultValue = NAppShellPart.window
}

/// The window's column: the header, the banners, the middle row taking the rest, and the status bar. It takes all the
/// room it is given, or a set height.
struct NAppShellLayout: Layout {
    let plan: NShellPlan
    /// The bottom panel's stored height, known while it is hidden too.
    let bottomHeight: CGFloat
    let height: CGFloat?
    let measure: NAppShellMeasure
    let banners: NAppShellBanners

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: height ?? proposal.height ?? 0)
    }

    /// The views of a slot, which stand next to each other.
    private func part(_ part: NAppShellPart, _ subviews: Subviews) -> Subviews {
        let all = subviews.indices.filter { subviews[$0][NAppShellPartKey.self] == part }
        return subviews[(all.first ?? 0)..<(all.last.map { $0 + 1 } ?? 0)]
    }

    /// How the views of a slot stand in it: one under the other as wide as the window, or side by side in a bar.
    private func stack(_ axis: Axis) -> NStackLayout {
        NStackLayout(axis: axis, spacing: 0, align: .stretch, justify: .start)
    }

    private func size(_ part: NAppShellPart, _ subviews: Subviews, _ axis: Axis, _ offer: ProposedViewSize) -> CGSize? {
        let views = self.part(part, subviews)
        guard !views.isEmpty else {
            return nil
        }
        var sizes = stack(axis).makeCache(subviews: views)
        return stack(axis).sizeThatFits(proposal: offer, subviews: views, cache: &sizes)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = bounds.width
        let across = ProposedViewSize(width: width, height: nil)
        let bannerViews = part(.banners, subviews)
        var none: () = ()
        let header = size(.header, subviews, .vertical, across)?.height ?? 0
        let banners = banners.sizeThatFits(proposal: across, subviews: bannerViews, cache: &none).height
        let status = size(.statusBar, subviews, .vertical, across)?.height ?? 0
        let body = CGRect(
            x: 0, y: header + banners, width: width, height: max(0, bounds.height - header - banners - status))
        func barWidth(_ bar: NAppShellPart) -> CGFloat? {
            size(bar, subviews, .horizontal, ProposedViewSize(width: nil, height: body.height))?.width
        }
        let (leftBar, rightBar) = (barWidth(.leftBar), barWidth(.rightBar))
        let places = plan.places(in: body.size, leftBar: leftBar, rightBar: rightBar)
        measure.places = places

        func place(_ slot: NAppShellPart, _ axis: Axis, in box: CGRect?) {
            guard let box = box?.offsetBy(dx: bounds.minX, dy: bounds.minY) else {
                return
            }
            let views = part(slot, subviews)
            var sizes = stack(axis).makeCache(subviews: views)
            stack(axis).placeSubviews(in: box, proposal: ProposedViewSize(box.size), subviews: views, cache: &sizes)
        }
        place(.header, .vertical, in: CGRect(x: 0, y: 0, width: width, height: header))
        place(.statusBar, .vertical, in: CGRect(x: 0, y: body.maxY, width: width, height: status))
        place(.leftBar, .horizontal, in: places.leftBar?.offsetBy(dx: 0, dy: body.minY))
        place(.rightBar, .horizontal, in: places.rightBar?.offsetBy(dx: 0, dy: body.minY))
        self.banners.placeSubviews(
            in: CGRect(x: bounds.minX, y: bounds.minY + header, width: width, height: banners), proposal: across,
            subviews: bannerViews, cache: &none)

        for subview in subviews {
            let box: CGRect? =
                switch subview[NAppShellPartKey.self] {
                case .window: CGRect(origin: .zero, size: bounds.size)
                case .header, .banners, .statusBar, .leftBar, .rightBar: nil
                case .panels: body
                case .editor: places.editor.offsetBy(dx: 0, dy: body.minY)
                case .handle(let panel): places.handle(of: panel)?.offsetBy(dx: 0, dy: body.minY)
                case .panel(let panel):
                    places.content(of: panel)?.offsetBy(dx: 0, dy: body.minY)
                        ?? parked(in: body.size, leftBar: leftBar, rightBar: rightBar)?
                        .offsetBy(dx: 0, dy: bounds.height)
                }
            guard let box else {
                continue
            }
            subview.place(
                at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.minY), anchor: .topLeading,
                proposal: ProposedViewSize(box.size))
        }
    }

    /// The hidden bottom panel's box at the size it opens with, so a terminal in it keeps its rows. It goes under the
    /// window's bottom edge, where it takes no pointer.
    private func parked(in size: CGSize, leftBar: CGFloat?, rightBar: CGFloat?) -> CGRect? {
        var open = plan
        open.bottom = bottomHeight
        return open.places(in: size, leftBar: leftBar, rightBar: rightBar).content(of: .bottom)
    }
}

/// The banners one under the other. In the rounded look each is a gap from the window's edges and from what is under
/// it; without banners it takes no room.
struct NAppShellBanners: Layout {
    let gap: CGFloat

    private func heights(_ width: CGFloat?, _ subviews: Subviews) -> [CGFloat] {
        let offer = ProposedViewSize(width: width.map { max(0, $0 - 2 * gap) }, height: nil)
        return subviews.map { $0.sizeThatFits(offer).height }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = heights(proposal.width, subviews).reduce(0) { $0 + $1 + gap }
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for (subview, height) in zip(subviews, heights(bounds.width, subviews)) {
            subview.place(
                at: CGPoint(x: bounds.minX + gap, y: top), anchor: .topLeading,
                proposal: ProposedViewSize(width: max(0, bounds.width - 2 * gap), height: height))
            top += height + gap
        }
    }
}

/// Cuts a panel's content at its box, with the rounded look's corners. The flat editor area's content may spill over
/// its box, as on the web: it keeps the modifier with room to spare, so changing the look keeps the content.
struct NAppShellClip: Shape {
    let radius: CGFloat
    var spills = false

    private static let spill: CGFloat = 10_000

    func path(in rect: CGRect) -> Path {
        if spills {
            return Path(rect.insetBy(dx: -Self.spill, dy: -Self.spill))
        }
        return radius > 0 ? RoundedRectangle(cornerRadius: radius, style: .circular).path(in: rect) : Path(rect)
    }
}

private struct ShellFrameKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// In a rounded app shell's bars and banners: an `NActivityBar` draws no fill or line of its own there, and an
    /// `NNotice` is a rounded panel without its line.
    var nibtreeInShellFrame: Bool {
        get { self[ShellFrameKey.self] }
        set { self[ShellFrameKey.self] = newValue }
    }
}

/// Whether a slot was left out: an `EmptyView`, or a builder's `if` that did not hold.
enum NSlot {
    static func isLeftOut<Content: View>(_ content: Content) -> Bool {
        Content.self == EmptyView.self || (content as? any NOptionalSlot)?.holdsNothing == true
    }
}

protocol NOptionalSlot {
    var holdsNothing: Bool { get }
}

extension Optional: NOptionalSlot {
    var holdsNothing: Bool {
        switch self {
        case .none: true
        case .some(let content): (content as? any NOptionalSlot)?.holdsNothing ?? false
        }
    }
}
