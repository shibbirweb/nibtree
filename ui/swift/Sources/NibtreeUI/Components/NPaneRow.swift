import NibtreeTokens
import SwiftUI

/// A pane of an `NPaneRow`: its key and its share of the width (data: any scale, only the proportions count).
public protocol NPaneShare {
    var key: String { get }
    var share: Double { get }
}

/// Views side by side in one panel, like split terminals: the Swift side of ui/web `PaneRow`
/// (docs/components/PaneRow.md). Each pane takes its share of the width, a line parts them, and the focused pane has
/// an accent line along its top when there is more than one. With `onresize`, a handle between two panes moves their
/// split: it gets the left pane's index, its new share of the whole width and the smallest share, for the app to
/// store. The row takes all the room it is given.
public struct NPaneRow<Pane: NPaneShare, Content: View>: View {
    private let panes: [Pane]
    private let focused: String?
    private let resizeLabel: String
    private let onresize: ((Int, Double, Double) -> Void)?
    private let pane: (Pane, Int) -> Content

    @Environment(\.nibtreePalette) private var palette
    /// The row's width at the last layout; a reference, so measuring never redraws.
    @State private var measure = NSplitMeasure()
    /// The width the handles work with, set the first time the pointer enters the row. The handles draw nothing until
    /// pointed at, so they are made only then (and kept, so a drag that leaves the row goes on), or always for
    /// VoiceOver.
    @State private var handleWidth: Double?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// A forced state (the parity check) needs the handles there to draw it.
    @Environment(\.nibtreeForcedState) private var forced

    public init(
        panes: [Pane], focused: String? = nil, resizeLabel: String = "Resize panes",
        onresize: ((Int, Double, Double) -> Void)? = nil, @ViewBuilder pane: @escaping (Pane, Int) -> Content
    ) {
        self.panes = panes
        self.focused = focused
        self.resizeLabel = resizeLabel
        self.onresize = onresize
        self.pane = pane
    }

    private var showsHandles: Bool {
        onresize != nil && panes.count > 1 && (handleWidth != nil || voiceOver || forced != nil)
    }

    /// Keeps the handles' width current while there are handles.
    private var reportWidth: (@MainActor @Sendable (Double) -> Void)? {
        guard showsHandles else {
            return nil
        }
        let handleWidth = $handleWidth
        return { width in handleWidth.wrappedValue = width }
    }

    public var body: some View {
        let shares = NPaneRowShares(shares: panes.map(\.share), resizable: onresize != nil)
        NPaneRowLayout(shares: shares, measure: measure, onWidth: reportWidth) {
            ForEach(Array(panes.enumerated()), id: \.element.key) { entry in
                pane(entry.element, entry.offset)
                    .paneFrame()
                    .layoutValue(key: NPaneRowRoleKey.self, value: .pane(entry.offset))
            }
            if panes.count > 1 {
                lines(shares).layoutValue(key: NPaneRowRoleKey.self, value: .lines)
            }
            if showsHandles {
                ForEach(1..<panes.count, id: \.self) { index in
                    handle(before: index, shares: shares)
                        .layoutValue(key: NPaneRowRoleKey.self, value: .handle(index))
                }
            }
        }
        .onHover { inside in
            if inside && handleWidth == nil && onresize != nil {
                handleWidth = measure.width
            }
        }
    }

    /// The line at the left edge of each pane after the first, and the focused pane's accent line: above the panes'
    /// content, under the handles.
    private func lines(_ shares: NPaneRowShares) -> some View {
        let focusedIndex = panes.firstIndex { $0.key == focused }
        let (line, accent) = (palette.color(.borderStrong), palette.color(.accent))
        return Canvas(opaque: false, rendersAsynchronously: false) { context, box in
            // WebKit draws box edges on whole device pixels.
            let scale = max(1, context.environment.displayScale)
            let snapped = { (value: CGFloat) in (value * scale).rounded() / scale }
            let spans = shares.spans(in: box.width)
            for span in spans.dropFirst() {
                let rect = CGRect(x: snapped(span.start - 1), y: 0, width: 1, height: box.height)
                context.fill(Path(rect), with: .color(line))
            }
            if let focusedIndex {
                let span = spans[focusedIndex]
                let (start, end) = (snapped(span.start), snapped(span.start + span.length))
                let rect = CGRect(x: start, y: 0, width: end - start, height: GMPaneRowTokens.focusLine)
                context.fill(Path(rect), with: .color(accent))
            }
        }
        .allowsHitTesting(false)
    }

    private func handle(before index: Int, shares: NPaneRowShares) -> some View {
        let width = handleWidth ?? measure.width
        let handle = shares.handle(after: index - 1, in: width)
        return NResizeHandle(
            size: handle.size, side: .left, preset: .pane, max: handle.max, defaultSize: handle.defaultSize,
            label: resizeLabel, inPanel: true,
            onresize: { size in
                if width > 0 {
                    onresize?(index - 1, size / width, Double(GMPanelMin.pane) / width)
                }
            })
    }
}
