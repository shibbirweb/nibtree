import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// PaneRow.svelte's share math, and the places its flex row gives the panes.
@Suite("Pane row")
struct PaneRowTests {
    private func row(_ shares: [Double], resizable: Bool = false) -> NPaneRowShares {
        NPaneRowShares(shares: shares, resizable: resizable)
    }

    /// Equal but for the last bits of a sum of fractions.
    private func near(_ value: Double, _ expected: Double) -> Bool {
        abs(value - expected) < 0.001
    }

    @Test("a total of 0 counts as 1, so empty shares give panes no width")
    func total() {
        #expect(row([1, 1, 2]).total == 4)
        #expect(row([]).total == 1)
        #expect(row([0, 0]).total == 1)
        #expect(row([0, 0]).spans(in: 100).map(\.length) == [0, 0])
    }

    @Test("one pane takes the whole row")
    func alone() {
        #expect(row([3]).spans(in: 320) == [NPaneRowShares.Span(start: 0, length: 320)])
        #expect(row([]).spans(in: 320).isEmpty)
    }

    @Test("panes share the width the lines leave, each after its line")
    func spans() {
        let spans = row([1, 1, 2]).spans(in: 402)
        #expect(spans.map(\.start) == [0, 101, 202])
        #expect(spans.map(\.length) == [100, 100, 200])
    }

    @Test("a handle takes one more point between two panes")
    func resizableSpans() {
        let spans = row([1, 1], resizable: true).spans(in: 322)
        #expect(spans.map(\.start) == [0, 162])
        #expect(spans.map(\.length) == [160, 160])
    }

    @Test("a row narrower than its lines gives its panes no width, never less")
    func tiny() {
        #expect(row([1, 1, 1], resizable: true).spans(in: 2).map(\.length) == [0, 0, 0])
    }

    @Test("only the proportions of the shares count")
    func proportions() {
        #expect(row([0.25, 0.25]).spans(in: 201) == row([2, 2]).spans(in: 201))
    }

    @Test("a handle sizes the left pane, leaves the right one the smallest pane, and resets to half of the two")
    func handles() {
        let smallest = Double(GMPanelMin.pane)
        let first = row([1, 1, 2], resizable: true).handle(after: 0, in: 1000)
        #expect(near(first.size, 250))
        #expect(near(first.max, 500 - smallest))
        #expect(near(first.defaultSize, 250))
        let second = row([1, 1, 2], resizable: true).handle(after: 1, in: 1000)
        #expect(near(second.size, 250))
        #expect(near(second.max, 750 - smallest))
        #expect(near(second.defaultSize, 375))
    }

    @Test("two panes with too little room keep the smallest pane as the largest size")
    func crowded() {
        #expect(row([1, 1], resizable: true).handle(after: 0, in: 100).max == Double(GMPanelMin.pane))
    }
}
