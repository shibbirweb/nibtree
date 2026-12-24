import CoreGraphics
import Testing

@testable import NibtreeUI

@Suite("DiffFrame")
struct DiffFrameTests {
    private typealias Span = NDiffFramePlan.Span

    @Test("the panes share the room beside the line between them")
    func panes() {
        let sides = plan(ratio: 0.25).panes(width: 401)
        #expect(sides.original == Span(start: 0, length: 100))
        #expect(sides.gap == Span(start: 100, length: 1))
        #expect(sides.modified == Span(start: 101, length: 300))
    }

    @Test("the panes stop short of the ruler, the find bars and labels do not")
    func ruler() {
        let ruled = plan(hasRuler: true)
        #expect(ruled.rulerWidth == 12)
        #expect(ruled.panes(width: 413).modified == Span(start: 201, length: 200))
        #expect(ruled.findBars(width: 401).modified == Span(start: 201, length: 200))
        #expect(ruled.gutter == 12)
    }

    @Test("a connector takes its gap, and its lines cover the first points of the modified side")
    func connector() {
        let connected = plan(connector: 52, hasRuler: true)
        let sides = connected.panes(width: 464)
        #expect(sides.original == Span(start: 0, length: 200))
        #expect(sides.modified == Span(start: 252, length: 200))
        #expect(connected.connectorSpan(width: 464) == Span(start: 200, length: 54))
        #expect(connected.gutter == 64)
        #expect(plan().connectorSpan(width: 464) == nil)
    }

    @Test("a label keeps its padding before the sides share the rest")
    func labels() {
        let sides = plan(ratio: 0.25).labels(width: 449)
        #expect(sides.original == Span(start: 12, length: 100))
        #expect(sides.gap == Span(start: 124, length: 1))
        #expect(sides.modified == Span(start: 137, length: 300))
        #expect(plan().labelsHeight == 24)
        #expect(plan(hasLabels: false).labelsHeight == 0)
    }

    @Test("inline has one pane over the whole width and no connector")
    func inline() {
        let inline = plan(layout: .inline, connector: 52)
        #expect(inline.connector == nil)
        #expect(inline.gutter == 0)
        #expect(inline.panes(width: 400).modified == Span(start: 0, length: 400))
        #expect(inline.panes(width: 400).original.length == 0)
    }

    @Test("the inline label and find bar take the modified side's share, as the web's flex-grow does")
    func inlineShare() {
        let inline = plan(layout: .inline, ratio: 0.25)
        #expect(inline.labels(width: 424).modified == Span(start: 12, length: 300))
        #expect(inline.findBars(width: 400).modified == Span(start: 0, length: 300))
    }

    @Test("a frame too narrow for its gap has no negative widths")
    func narrow() {
        let sides = plan(connector: 52, hasRuler: true).panes(width: 20)
        #expect(sides.original.length == 0)
        #expect(sides.modified.length == 0)
        #expect(plan(layout: .inline).labels(width: 10).modified.length == 0)
    }

    @Test("inline names give way in proportion to their length, the arrow does not")
    func joined() {
        let roomy = NDiffFramePlan.joined(original: 50, modified: 80, arrow: 11, room: 400)
        #expect(roomy.original == Span(start: 0, length: 50))
        #expect(roomy.gap == Span(start: 56, length: 11))
        #expect(roomy.modified == Span(start: 73, length: 80))
        let tight = NDiffFramePlan.joined(original: 100, modified: 300, arrow: 11, room: 223)
        #expect(abs(tight.original.length - 50) < 0.01)
        #expect(tight.gap.length == 11)
        #expect(abs(tight.modified.length - 150) < 0.01)
    }

    @MainActor
    @Test("the tooltips name each side, or both at once inline")
    func tips() {
        let names = NDiffSideLabels(original: "Index", modified: "Working tree")
        #expect(NDiffFrameLook(sideLabels: names, layout: .split).tips == ["Index", "Working tree"])
        #expect(NDiffFrameLook(sideLabels: names, layout: .inline).tips == ["Index to Working tree"])
        #expect(NDiffFrameLook(sideLabels: nil, layout: .split).spoken.isEmpty)
    }

    @Test("edges land on the window's device pixels")
    func edges() {
        let placed = NDiffFramePlaced()
        #expect(placed.edge(10.3, scale: 2) == 10.5)
        placed.origin = CGPoint(x: 0.25, y: 0)
        #expect(placed.edge(10.3, scale: 2) == 10)
        #expect(placed.edge(10.3, scale: 2, vertical: true) == 10.5)
    }

    private func plan(
        layout: NDiffFrameLayout = .split, connector: CGFloat? = nil, hasRuler: Bool = false, hasLabels: Bool = true,
        ratio: Double = 0.5
    ) -> NDiffFramePlan {
        NDiffFramePlan(layout: layout, connector: connector, hasRuler: hasRuler, hasLabels: hasLabels, ratio: ratio)
    }
}
