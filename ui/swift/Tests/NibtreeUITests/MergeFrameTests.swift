import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("MergeFrame")
struct MergeFrameTests {
    private typealias Span = NMergeFramePlan.Span

    @Test("moving one edge of the split leaves the other")
    func moves() {
        let split = NThreeSplit(leftEnd: 0.3, rightStart: 0.7)
        #expect(split.moved(.leftEnd, to: 0.4) == NThreeSplit(leftEnd: 0.4, rightStart: 0.7))
        #expect(split.moved(.rightStart, to: 0.6) == NThreeSplit(leftEnd: 0.3, rightStart: 0.6))
        #expect(split.moved(.leftEnd, to: .nan) == split)
    }

    @Test("every pane keeps its least share")
    func leastShare() {
        let split = NThreeSplit(leftEnd: 0.3, rightStart: 0.7)
        #expect(split.moved(.leftEnd, to: 0).leftEnd == 0.15)
        #expect(abs(split.moved(.leftEnd, to: 0.69).leftEnd - 0.55) < 1e-9)
        #expect(abs(split.moved(.rightStart, to: 0.31).rightStart - 0.45) < 1e-9)
        #expect(abs(split.moved(.rightStart, to: 1).rightStart - 0.85) < 1e-9)
    }

    @Test("a saved split is read, or falls back to even thirds")
    func read() {
        #expect(NThreeSplit.read([0.2, 0.6]) == NThreeSplit(leftEnd: 0.2, rightStart: 0.6))
        #expect(NThreeSplit.read([1.0 / 3, 2.0 / 3]) == .even)
        let bad: [[Double]?] = [nil, [0.5], [0.05, 0.6], [0.5, 0.55], [0.3, 0.95], [0.3, .infinity]]
        for saved in bad {
            #expect(NThreeSplit.read(saved) == .even)
        }
    }

    @Test("the panes share the room beside the two connectors")
    func panes() {
        let wide = plan()
        let panes = wide.panes(width: 504)
        #expect(panes.left == Span(start: 0, length: 100))
        #expect(wide.connector(.left, width: 504) == Span(start: 100, length: 52))
        #expect(panes.result == Span(start: 152, length: 200))
        #expect(wide.connector(.right, width: 504) == Span(start: 352, length: 52))
        #expect(panes.right == Span(start: 404, length: 100))
    }

    @Test("a connector is narrow without handlers, or on a side that gets no buttons")
    func narrowGaps() {
        let bare = plan(hasActions: false)
        #expect(bare.gap == 32)
        #expect(bare.leftConnector == 32)
        let one = plan(actionSides: [.left])
        #expect(one.gap == 52)
        #expect(one.leftConnector == 52)
        #expect(one.rightConnector == 32)
    }

    @Test("a title keeps its padding before the three share the rest")
    func titles() {
        let titles = plan().titles(width: 576)
        #expect(titles.left == Span(start: 12, length: 100))
        #expect(titles.result == Span(start: 188, length: 200))
        #expect(titles.right == Span(start: 464, length: 100))
        #expect(plan().titles(width: 60).result.length == 0)
    }

    @Test("a handle's ratio lands on its connector's left edge")
    func handles() {
        let wide = plan()
        let shared = wide.handleBox(.leftEnd, width: 504).length - wide.gap
        #expect(shared == 400)
        #expect(wide.handleBox(.leftEnd, width: 504).start + shared * 0.25 == 100)
        #expect(wide.handleBox(.rightStart, width: 504).start + shared * 0.75 == 352)
    }

    @MainActor
    @Test("the titles are one line high with their padding and line, or only those without words")
    func titleHeight() {
        let look = NMergeFrameLook(labels: NMergeLabels(), fileName: "a.ts")
        #expect(look.titleHeight == look.left.line.height + 2 * GMMergeViewTokens.labelPaddingY + 1)
        let empty = NMergeFrameLook(labels: NMergeLabels(left: "", result: "", right: ""), fileName: "")
        #expect(empty.titleHeight == 11)
        #expect(empty.spoken.isEmpty)
    }

    @MainActor
    @Test("the file name comes after the result's title, with a space only between two words")
    func words() {
        let look = NMergeFrameLook(labels: NMergeLabels(), fileName: "a.ts")
        #expect(look.spoken == "Yours, Result a.ts, Theirs")
        #expect(NMergeFrameLook(labels: NMergeLabels(), fileName: "").result.text == "Result")
        #expect(NMergeFrameLook(labels: NMergeLabels(result: ""), fileName: "a.ts").result.text.isEmpty)
        #expect(look.tip(.right) == "Theirs")
    }

    private func plan(
        hasActions: Bool = true, actionSides: [NConnectorSide] = [.left, .right]
    ) -> NMergeFramePlan {
        NMergeFramePlan(
            split: NThreeSplit(leftEnd: 0.25, rightStart: 0.75), hasActions: hasActions, actionSides: actionSides,
            titleHeight: 26)
    }
}
