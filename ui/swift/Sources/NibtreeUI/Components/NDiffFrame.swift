import AppKit
import NibtreeTokens
import SwiftUI

/// A diff side by side, or in one column.
public enum NDiffFrameLayout: String, CaseIterable, Sendable {
    case split, inline
}

/// The names over a diff's two sides (ui/web `sideLabels`).
public struct NDiffSideLabels: Equatable, Sendable {
    public let original: String
    public let modified: String

    public init(original: String, modified: String) {
        self.original = original
        self.modified = modified
    }
}

/// The frame of a diff whose editors the caller builds: the Swift side of ui/web `DiffFrame`
/// (docs/components/DiffFrame.md). The sides' names, a find bar over each side, the panes and the handle between them.
/// The labels, find bars and panes share `ratio`, so they stay lined up; without a binding the frame keeps it itself.
///
/// The web hands over its elements with `onready`; here the editors are the `original` and `modified` content and the
/// find bars `findOriginal` and `findModified`. A find bar's room is there only while its slot draws something. The
/// `inline` layout has one column: it shows `modified` and `findModified` alone, and `modified` keeps its state when
/// the layout changes.
///
/// With `ribbons` (side by side), measured from the panes' top, an `NMergeConnector` joins every change's lines, with
/// an arrow on it for `onapply` and a revert button for `onrevert`; without them the gap is narrow. `ruler` leaves room
/// at the right for a change overview, which is the `overview` content. The panes scroll themselves; the caller keeps
/// them in step. `oncontextmenu` gets the right click in the panes, in place of an editor's own menu.
public struct NDiffFrame<
    Original: View, Modified: View, FindOriginal: View, FindModified: View, Overview: View
>: View {
    private let layout: NDiffFrameLayout
    private let label: String
    private var look: NDiffFrameLook
    private let ribbons: [NConnectorRibbon]?
    private let applySide: NConnectorSide
    private let onapply: ((Int) -> Void)?
    private let applyTitle: String?
    private let onrevert: ((Int) -> Void)?
    private let revertTitle: String?
    private let colors: NConnectorColors
    private let ruler: Bool
    private let ratio: Binding<Double>?
    private let oncommitratio: ((Double) -> Void)?
    private let oncontextmenu: ((NSEvent) -> Void)?
    private let original: Original
    private let modified: Modified
    private let findOriginal: FindOriginal
    private let findModified: FindModified
    private let overview: Overview

    /// The split without a binding.
    @State private var ownRatio = 0.5
    /// The handle and the tooltips draw nothing at rest, so they are made the first time the pointer enters the frame
    /// (and kept, so a drag that leaves it goes on), or always for VoiceOver.
    @State private var interactive = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.nibtreePalette) private var palette
    /// A forced state (the parity check) needs the handle there to draw it.
    @Environment(\.nibtreeForcedState) private var forced

    /// `ratio` (0 to 1) is data: the split the user drags.
    public init(
        layout: NDiffFrameLayout = .split, label: String, sideLabels: NDiffSideLabels? = nil,
        ribbons: [NConnectorRibbon]? = nil, applySide: NConnectorSide = .left, onapply: ((Int) -> Void)? = nil,
        applyTitle: String? = nil, onrevert: ((Int) -> Void)? = nil, revertTitle: String? = nil,
        colors: NConnectorColors = .kinds, ruler: Bool = false, ratio: Binding<Double>? = nil,
        oncommitratio: ((Double) -> Void)? = nil, oncontextmenu: ((NSEvent) -> Void)? = nil,
        @ViewBuilder original: () -> Original,
        @ViewBuilder modified: () -> Modified,
        @ViewBuilder findOriginal: () -> FindOriginal = { EmptyView() },
        @ViewBuilder findModified: () -> FindModified = { EmptyView() },
        @ViewBuilder overview: () -> Overview = { EmptyView() }
    ) {
        self.layout = layout
        self.label = label
        look = NDiffFrameLook(sideLabels: sideLabels, layout: layout)
        self.ribbons = ribbons
        self.applySide = applySide
        self.onapply = onapply
        self.applyTitle = applyTitle
        self.onrevert = onrevert
        self.revertTitle = revertTitle
        self.colors = colors
        self.ruler = ruler
        self.ratio = ratio
        self.oncommitratio = oncommitratio
        self.oncontextmenu = oncontextmenu
        self.original = original()
        self.modified = modified()
        self.findOriginal = findOriginal()
        self.findModified = findModified()
        self.overview = overview()
    }

    public var body: some View {
        let plan = plan
        NDiffFramePlacement(plan: plan, placed: look.placed) {
            face(plan)
            panes
            findBars(plan)
            if ruler {
                overview.layoutValue(key: NDiffFrameRoleKey.self, value: .overview)
            }
            connector
            controls(plan)
        }
        .onHover { inside in
            if inside && !interactive {
                interactive = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    /// Ends the line between the sides with text that is `height` tall, as the web does when both sides scroll as one.
    func divided(to height: CGFloat) -> Self {
        var frame = self
        frame.look.divider = height
        return frame
    }

    private var split: Binding<Double> { ratio ?? $ownRatio }

    private var plan: NDiffFramePlan {
        // Narrow when the connector draws ribbons alone.
        let gap = onapply == nil && onrevert == nil ? GMMergeViewTokens.ribbonGap : GMMergeViewTokens.gap
        return NDiffFramePlan(
            layout: layout, connector: ribbons == nil ? nil : gap, hasRuler: ruler, hasLabels: look.original != nil,
            ratio: split.wrappedValue)
    }

    private func face(_ plan: NDiffFramePlan) -> some View {
        let look = look
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(plan, size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityLabel(look.spoken)
        .accessibilityHidden(look.spoken.isEmpty)
        .layoutValue(key: NDiffFrameRoleKey.self, value: .face)
    }

    @ViewBuilder
    private var panes: some View {
        if layout == .split {
            pane(original).layoutValue(key: NDiffFrameRoleKey.self, value: .original)
        }
        pane(modified).layoutValue(key: NDiffFrameRoleKey.self, value: .modified)
    }

    /// A side's editor in a column, cut at the side's edges.
    private func pane(_ content: some View) -> some View {
        let column = NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
        return column { content }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
    }

    /// The find bars, over a canvas that covers the frame's own drawing. A frame that never has one costs nothing.
    @ViewBuilder
    private func findBars(_ plan: NDiffFramePlan) -> some View {
        if FindOriginal.self != EmptyView.self || FindModified.self != EmptyView.self {
            findFace(plan)
            if layout == .split {
                findOriginal.layoutValue(key: NDiffFrameRoleKey.self, value: .findOriginal)
            }
            findModified.layoutValue(key: NDiffFrameRoleKey.self, value: .findModified)
        }
    }

    private func findFace(_ plan: NDiffFramePlan) -> some View {
        let look = look
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.drawFindBars(plan, size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityHidden(true)
        .layoutValue(key: NDiffFrameRoleKey.self, value: .findFace)
    }

    /// The connector fills its own box, so the color behind it shows only as the line on each side.
    @ViewBuilder
    private var connector: some View {
        if layout == .split, let ribbons {
            NMergeConnector(
                ribbons: ribbons, side: applySide, onApply: onapply, onRevert: onrevert, applyTitle: applyTitle,
                revertTitle: revertTitle, colors: colors
            )
            .padding(.horizontal, NDiffFramePlan.line)
            .background(palette.color(.borderStrong))
            .layoutValue(key: NDiffFrameRoleKey.self, value: .connector)
        }
    }

    @ViewBuilder
    private func controls(_ plan: NDiffFramePlan) -> some View {
        if layout == .split && (interactive || voiceOver || forced != nil) {
            NSplitHandle(
                ratio: split, gutter: Double(plan.gutter), label: "Resize the two sides of the diff",
                oncommit: oncommitratio
            )
            .layoutValue(key: NDiffFrameRoleKey.self, value: .handle)
        }
        if interactive {
            let tips = look.tips
            ForEach(tips.indices, id: \.self) { place in
                Color.clear
                    .contentShape(Rectangle())
                    .modifier(NHoverHelp(text: tips[place]))
                    .accessibilityHidden(true)
                    .layoutValue(key: NDiffFrameRoleKey.self, value: .tip(place))
            }
        }
        if let oncontextmenu {
            NDiffFrameMenu(oncontextmenu: oncontextmenu)
                .layoutValue(key: NDiffFrameRoleKey.self, value: .menu)
        }
    }
}
