import NibtreeTokens
import SwiftUI

/// One value for the left connector of an `NMergeFrame` and one for the right (ui/web `{ left, right }`).
public struct NMergeSides<Value: Equatable & Sendable>: Equatable, Sendable {
    public let left: Value
    public let right: Value

    public init(left: Value, right: Value) {
        self.left = left
        self.right = right
    }

    /// The same on both sides.
    public init(_ both: Value) {
        self.init(left: both, right: both)
    }

    subscript(side: NConnectorSide) -> Value { side == .left ? left : right }
}

/// The frame of a 3-way merge whose editors the caller builds: the Swift side of ui/web `MergeFrame`
/// (docs/components/MergeFrame.md). The panes' titles, the three panes, and an `NMergeConnector` in each gap between
/// them. The titles and the panes share `split`, which a drag on a connector's edge moves and a double-click makes
/// even; without a binding the frame keeps it itself.
///
/// The web hands over its elements with `onready`; here the editors are the `left`, `result` and `right` content.
/// They scroll themselves, and the caller measures the ribbons from the panes' top. `leftRibbons` go from the left pane
/// to the result, `rightRibbons` from the result to the right pane.
///
/// A chunk's button shows only with its handler (`onapply`, `onignore`, `onrevert`), which gets the ribbon's `index`
/// and side, and only on the connectors in `actionSides`. Without handlers the gaps are narrow.
public struct NMergeFrame<Left: View, Result: View, Right: View>: View {
    private let label: String
    private let look: NMergeFrameLook
    private let height: NViewHeight
    private let leftRibbons: [NConnectorRibbon]
    private let rightRibbons: [NConnectorRibbon]
    private let onapply: ((Int, NConnectorSide) -> Void)?
    private let onignore: ((Int, NConnectorSide) -> Void)?
    private let onrevert: ((Int, NConnectorSide) -> Void)?
    private let applyTitles: NMergeSides<String>?
    private let revertTitle: String?
    private let actionSides: [NConnectorSide]
    private let colors: NMergeSides<NConnectorColors>
    private let split: Binding<NThreeSplit>?
    private let oncommitsplit: ((NThreeSplit) -> Void)?
    private let left: Left
    private let result: Result
    private let right: Right

    /// The split without a binding.
    @State private var ownSplit = NThreeSplit.even
    /// The handles and the tooltips draw nothing at rest, so they are made the first time the pointer enters the frame
    /// (and kept, so a drag that leaves it goes on), or always for VoiceOver.
    @State private var interactive = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// A forced state (the parity check) needs the handles there to draw it.
    @Environment(\.nibtreeForcedState) private var forced

    public init(
        label: String, labels: NMergeLabels = NMergeLabels(), fileName: String = "", height: NViewHeight = .fill,
        leftRibbons: [NConnectorRibbon] = [], rightRibbons: [NConnectorRibbon] = [],
        onapply: ((Int, NConnectorSide) -> Void)? = nil, onignore: ((Int, NConnectorSide) -> Void)? = nil,
        onrevert: ((Int, NConnectorSide) -> Void)? = nil, applyTitles: NMergeSides<String>? = nil,
        revertTitle: String? = nil, actionSides: [NConnectorSide] = [.left, .right],
        colors: NMergeSides<NConnectorColors> = NMergeSides(.kinds), split: Binding<NThreeSplit>? = nil,
        oncommitsplit: ((NThreeSplit) -> Void)? = nil,
        @ViewBuilder left: () -> Left,
        @ViewBuilder result: () -> Result,
        @ViewBuilder right: () -> Right
    ) {
        self.label = label
        look = NMergeFrameLook(labels: labels, fileName: fileName)
        self.height = height
        self.leftRibbons = leftRibbons
        self.rightRibbons = rightRibbons
        self.onapply = onapply
        self.onignore = onignore
        self.onrevert = onrevert
        self.applyTitles = applyTitles
        self.revertTitle = revertTitle
        self.actionSides = actionSides
        self.colors = colors
        self.split = split
        self.oncommitsplit = oncommitsplit
        self.left = left()
        self.result = result()
        self.right = right()
    }

    public var body: some View {
        let plan = plan
        NMergeFramePlacement(plan: plan, placed: look.placed) {
            face(plan)
            pane(left).layoutValue(key: NMergeFrameRoleKey.self, value: .left)
            pane(result).layoutValue(key: NMergeFrameRoleKey.self, value: .result)
            pane(right).layoutValue(key: NMergeFrameRoleKey.self, value: .right)
            connector(.left, ribbons: leftRibbons)
            connector(.right, ribbons: rightRibbons)
            controls(plan)
        }
        .frame(height: height.points)
        .onHover { inside in
            if inside && !interactive {
                interactive = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: height.points == nil)
        .layoutValue(key: NStackShrinks.self, value: height.points == nil)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var shownSplit: Binding<NThreeSplit> { split ?? $ownSplit }

    private var plan: NMergeFramePlan {
        NMergeFramePlan(
            split: shownSplit.wrappedValue, hasActions: onapply != nil || onignore != nil || onrevert != nil,
            actionSides: actionSides, titleHeight: look.titleHeight)
    }

    private func face(_ plan: NMergeFramePlan) -> some View {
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
        .layoutValue(key: NMergeFrameRoleKey.self, value: .face)
    }

    /// A pane's editor in a column, cut at the pane's edges.
    private func pane(_ content: some View) -> some View {
        let column = NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
        return column { content }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
    }

    private func connector(_ side: NConnectorSide, ribbons: [NConnectorRibbon]) -> some View {
        NMergeConnector(
            ribbons: ribbons, side: side, onApply: handler(onapply, side), onIgnore: handler(onignore, side),
            onRevert: handler(onrevert, side), applyTitle: applyTitles?[side], revertTitle: revertTitle,
            colors: colors[side]
        )
        .layoutValue(key: NMergeFrameRoleKey.self, value: .connector(side))
    }

    /// The connector's own handler for `action`; nil, for no button, without one or on a side that gets none.
    private func handler(_ action: ((Int, NConnectorSide) -> Void)?, _ side: NConnectorSide) -> ((Int) -> Void)? {
        guard let action, actionSides.contains(side) else {
            return nil
        }
        return { index in action(index, side) }
    }

    @ViewBuilder
    private func controls(_ plan: NMergeFramePlan) -> some View {
        if interactive || voiceOver || forced != nil {
            handle(.leftEnd, label: "Resize the left and middle panes", plan: plan)
            handle(.rightStart, label: "Resize the middle and right panes", plan: plan)
        }
        if interactive {
            tip(.left)
            tip(.right)
        }
    }

    private func handle(_ edge: NThreeSplit.Edge, label: String, plan: NMergeFramePlan) -> some View {
        let split = shownSplit
        let ratio = Binding<Double>(
            get: { split.wrappedValue[edge] },
            set: { ratio in split.wrappedValue = split.wrappedValue.moved(edge, to: ratio) })
        return NSplitHandle(
            ratio: ratio, gutter: Double(plan.gap), resetRatio: NThreeSplit.even[edge], label: label,
            oncommit: { _ in oncommitsplit?(split.wrappedValue) }
        )
        .layoutValue(key: NMergeFrameRoleKey.self, value: .handle(edge))
    }

    /// The left and the right title have their words as a tooltip, for when they are cut.
    @ViewBuilder
    private func tip(_ side: NConnectorSide) -> some View {
        let text = look.tip(side)
        if !text.isEmpty {
            Color.clear
                .contentShape(Rectangle())
                .modifier(NHoverHelp(text: text))
                .accessibilityHidden(true)
                .layoutValue(key: NMergeFrameRoleKey.self, value: .tip(side))
        }
    }
}
