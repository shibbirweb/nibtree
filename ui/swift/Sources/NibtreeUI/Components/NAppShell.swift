import NibtreeTokens
import SwiftUI

/// An app shell's look: lines between panels, or rounded panels on the window's color.
public enum NAppShellStyle: String, CaseIterable, Sendable {
    case flat, rounded
}

/// The window layout: the Swift side of ui/web `AppShell` (docs/components/AppShell.md). The header and banners are on
/// top, activity bars on the outer edges, a resizable panel on each side, the editors with an optional bottom panel in
/// the middle, and the status bar under it all. Use it once per window.
///
/// Leave a slot out, or give it an `if` that does not hold, to hide that part. Panel sizes are data the user drags,
/// bound so the app can store them (`oncommit` when a drag ended); without a binding the shell keeps them itself. The
/// editors keep their smallest width and height. `bottomHidden` closes the bottom panel but keeps what runs in it.
/// In the rounded look `tint` is the project's glow from the window's top left corner; give the header and the status
/// bar their rounded look too. Every banner gets the panels' corners then. An icon of an `NActivityBar` that is
/// `movable` can be dragged from one bar to the other. `height` is `.fill` for the parent's, or a set one.
public struct NAppShell<
    Header: View, Banners: View, LeftBar: View, Sidebar: View, Editor: View, Bottom: View, RightPanel: View,
    RightBar: View, Status: View
>: View {
    private let look: NAppShellLook
    private let height: NViewHeight
    private let sidebarWidth: Binding<Double>?
    private let rightWidth: Binding<Double>?
    private let bottomHeight: Binding<Double>?
    private let sidebarLabel: String
    private let rightLabel: String
    private let bottomLabel: String
    private let bottomHidden: Bool
    private let oncommit: (() -> Void)?
    private let header: Header
    private let banners: Banners
    private let leftBar: LeftBar
    private let sidebar: Sidebar
    private let editor: Editor
    private let bottom: Bottom
    private let right: RightPanel
    private let rightBar: RightBar
    private let statusBar: Status

    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let measure: NAppShellMeasure
        let activityDrag: NActivityDrag
        /// The sizes without a binding.
        var own: NAppShellSizes = NAppShellSizes()
        /// The handles draw nothing until pointed at, so they are made the first time the pointer enters the shell, or
        /// always for VoiceOver.
        var interactive: Bool = false
    }

    @State private var kept = Kept(measure: NAppShellMeasure(), activityDrag: NActivityDrag())
    private var measure: NAppShellMeasure { kept.measure }
    private var own: NAppShellSizes { get { kept.own } nonmutating set { kept.own = newValue } }
    private var interactive: Bool { get { kept.interactive } nonmutating set { kept.interactive = newValue } }
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// `sidebarWidth`, `rightWidth` and `bottomHeight` are points (data: the panels' dragged sizes).
    public init(
        look: NAppShellStyle = .flat, tint: NProjectTint = .none, height: NViewHeight = .fill,
        sidebarWidth: Binding<Double>? = nil, rightWidth: Binding<Double>? = nil,
        bottomHeight: Binding<Double>? = nil, sidebarLabel: String = "Resize sidebar",
        rightLabel: String = "Resize right sidebar", bottomLabel: String = "Resize bottom panel",
        bottomHidden: Bool = false, oncommit: (() -> Void)? = nil,
        @ViewBuilder header: () -> Header = { EmptyView() },
        @ViewBuilder banners: () -> Banners = { EmptyView() },
        @ViewBuilder leftBar: () -> LeftBar = { EmptyView() },
        @ViewBuilder sidebar: () -> Sidebar = { EmptyView() },
        @ViewBuilder editor: () -> Editor,
        @ViewBuilder bottom: () -> Bottom = { EmptyView() },
        @ViewBuilder right: () -> RightPanel = { EmptyView() },
        @ViewBuilder rightBar: () -> RightBar = { EmptyView() },
        @ViewBuilder statusBar: () -> Status = { EmptyView() }
    ) {
        self.look = NAppShellLook(style: look, tint: tint)
        self.height = height
        self.sidebarWidth = sidebarWidth
        self.rightWidth = rightWidth
        self.bottomHeight = bottomHeight
        self.sidebarLabel = sidebarLabel
        self.rightLabel = rightLabel
        self.bottomLabel = bottomLabel
        self.bottomHidden = bottomHidden
        self.oncommit = oncommit
        self.header = header()
        self.banners = banners()
        self.leftBar = leftBar()
        self.sidebar = sidebar()
        self.editor = editor()
        self.bottom = bottom()
        self.right = right()
        self.rightBar = rightBar()
        self.statusBar = statusBar()
    }

    private var sidebarSize: Binding<Double> { sidebarWidth ?? $kept.own.sidebar }
    private var rightSize: Binding<Double> { rightWidth ?? $kept.own.right }
    private var bottomSize: Binding<Double> { bottomHeight ?? $kept.own.bottom }

    private var plan: NShellPlan {
        NShellPlan(
            rounded: look.rounded,
            sidebar: NSlot.isLeftOut(sidebar) ? nil : CGFloat(sidebarSize.wrappedValue),
            right: NSlot.isLeftOut(right) ? nil : CGFloat(rightSize.wrappedValue),
            bottom: bottomHidden || NSlot.isLeftOut(bottom) ? nil : CGFloat(bottomSize.wrappedValue))
    }

    public var body: some View {
        let plan = plan
        NAppShellLayout(
            plan: plan, bottomHeight: CGFloat(bottomSize.wrappedValue), height: height.points, measure: measure,
            banners: NAppShellBanners(gap: look.rounded ? GMAppShellTokens.panelGap : 0)
        ) {
            window
            panels
            if hasEdges {
                edges
            }
            if plan.sidebar != nil {
                panel(sidebar, .sidebar, label: "Left panel")
            }
            filled(editor, spills: !look.rounded).layoutValue(key: NAppShellPartKey.self, value: .editor)
            if !NSlot.isLeftOut(bottom) {
                // Kept while hidden, so what runs in it (parked terminals) keeps running.
                panel(bottom, .bottom, label: "Bottom panel")
                    .opacity(bottomHidden ? 0 : 1)
                    .allowsHitTesting(!bottomHidden)
                    .accessibilityHidden(bottomHidden)
            }
            if plan.right != nil {
                panel(right, .right, label: "Right panel")
            }
            if interactive || voiceOver {
                handles(plan)
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            if inside && !interactive {
                interactive = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: height.points == nil)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    /// Whether there is anything around the panels: one choice for all five slots.
    private var hasEdges: Bool {
        !(NSlot.isLeftOut(header) && NSlot.isLeftOut(banners) && NSlot.isLeftOut(statusBar)
            && NSlot.isLeftOut(leftBar) && NSlot.isLeftOut(rightBar))
    }

    /// The parts as wide as the window and the bars, whose views stand in the shell's own layout.
    @ViewBuilder
    private var edges: some View {
        header.layoutValue(key: NAppShellPartKey.self, value: .header)
        banners
            .environment(\.nibtreeInShellFrame, look.rounded)
            // Each banner on its own, whatever it is.
            .clipShape(clip(spills: !look.rounded))
            .layoutValue(key: NAppShellPartKey.self, value: .banners)
        statusBar.layoutValue(key: NAppShellPartKey.self, value: .statusBar)
        leftBar
            .environment(\.nibtreeInShellFrame, look.rounded)
            .environment(\.nibtreeActivityDrag, kept.activityDrag)
            .layoutValue(key: NAppShellPartKey.self, value: .leftBar)
        rightBar
            .environment(\.nibtreeInShellFrame, look.rounded)
            .environment(\.nibtreeActivityDrag, kept.activityDrag)
            .layoutValue(key: NAppShellPartKey.self, value: .rightBar)
    }

    private var window: some View {
        let look = look
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    look.drawWindow(size: size, palette: palette, in: cg)
                }
            }
        }
        .layoutValue(key: NAppShellPartKey.self, value: .window)
    }

    /// As big as the middle row, so it draws again when a banner comes or goes. A panel that comes or goes changes no
    /// size, and this may draw before the layout has placed it: so it works the places out itself, from the plan.
    private var panels: some View {
        let (look, measure, plan) = (look, measure, plan)
        let (hasLeftBar, hasRightBar) = (!NSlot.isLeftOut(leftBar), !NSlot.isLeftOut(rightBar))
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    let last = measure.places
                    // A bar that has just come was not measured yet.
                    let places = plan.places(
                        in: size, leftBar: hasLeftBar ? last.leftBar?.width ?? GMActivityBarTokens.width : nil,
                        rightBar: hasRightBar ? last.rightBar?.width ?? GMActivityBarTokens.width : nil)
                    look.drawPanels(places, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .layoutValue(key: NAppShellPartKey.self, value: .panels)
    }

    private func panel(_ content: some View, _ panel: NShellPanel, label: String) -> some View {
        filled(content)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .layoutValue(key: NAppShellPartKey.self, value: .panel(panel))
    }

    /// Content in a column that fills its box and is cut at it, like the web's flex panels.
    private func filled(_ content: some View, spills: Bool = false) -> some View {
        let column = NStackLayout(
            axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true, boxed: true)
        return column { content }
            .clipShape(clip(spills: spills))
    }

    private func clip(spills: Bool) -> NAppShellClip {
        NAppShellClip(radius: look.rounded ? GMAppShellTokens.panelRadius : 0, spills: spills)
    }

    @ViewBuilder
    private func handles(_ plan: NShellPlan) -> some View {
        if plan.sidebar != nil {
            handle(.sidebar, side: .left, size: sidebarSize, label: sidebarLabel)
        }
        if plan.bottom != nil {
            handle(.bottom, side: .bottom, size: bottomSize, label: bottomLabel)
        }
        if plan.right != nil {
            handle(.right, side: .right, size: rightSize, label: rightLabel)
        }
    }

    private func handle(
        _ panel: NShellPanel, side: NPanelSide, size: Binding<Double>, label: String
    ) -> some View {
        let (measure, oncommit) = (measure, oncommit)
        return NResizeHandle(
            size: size.wrappedValue, side: side, preset: panel == .bottom ? .bottom : .sidebar,
            maxSize: { Double(measure.places.limit(of: panel)) },
            shownSize: { measure.places.size(of: panel).map { Double($0) } }, label: label,
            onresize: { size.wrappedValue = $0 }, oncommit: { _ in oncommit?() }
        )
        .layoutValue(key: NAppShellPartKey.self, value: .handle(panel))
    }
}

/// The panel sizes a shell without bindings keeps.
private struct NAppShellSizes {
    var sidebar = Double(NPanelPreset.sidebar.defaultSize)
    var right = Double(NPanelPreset.sidebar.defaultSize)
    var bottom = Double(NPanelPreset.bottom.defaultSize)
}
