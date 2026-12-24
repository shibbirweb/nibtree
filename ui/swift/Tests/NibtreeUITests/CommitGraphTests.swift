import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("CommitGraph")
struct CommitGraphTests {
    @Test("lanes are the token gap apart after the token pad, and at most 24 count")
    func lanes() {
        #expect(NGraphModel.laneX(0) == 9)
        #expect(NGraphModel.laneX(2) == 37)
        #expect(NCommitGraph.width(laneCount: 1) == 18)
        #expect(NCommitGraph.width(laneCount: 3) == 46)
        #expect(NCommitGraph.width(laneCount: 0) == 18)
        #expect(NCommitGraph.width(laneCount: 99) == NCommitGraph.width(laneCount: 24))
    }

    @Test("lane colors cycle, for negative indexes too")
    func colors() {
        #expect(NGraphModel.laneColor(0) == 0)
        #expect(NGraphModel.laneColor(9) == 1)
        #expect(NGraphModel.laneColor(-1) == 7)
        #expect(NCommitGraphLook.laneColors.count == 8)
    }

    @Test("pass, in and out lines, curving between lanes as the web's paths do")
    func lines() {
        let row = NGraphRow(
            lane: 0, color: 0,
            edges: [NGraphRow.pass, 1, 1, 1, NGraphRow.into, 0, 0, 0, NGraphRow.out, 0, 1, 2])
        let lines = NGraphModel.lines(row, height: 26)
        #expect(
            lines == [
                NGraphLine(start: CGPoint(x: 23, y: 0), end: CGPoint(x: 23, y: 26), color: 1),
                NGraphLine(start: CGPoint(x: 9, y: 0), end: CGPoint(x: 9, y: 13), color: 0),
                NGraphLine(start: CGPoint(x: 9, y: 13), end: CGPoint(x: 23, y: 26), color: 2),
            ])
        #expect(lines.map(\.isStraight) == [true, true, false])
        // M9 13C9 26 23 13 23 26
        #expect(lines.last?.control1 == CGPoint(x: 9, y: 26))
        #expect(lines.last?.control2 == CGPoint(x: 23, y: 13))
    }

    @Test("no edges, and numbers short of a whole edge, draw no line")
    func partial() {
        #expect(NGraphModel.lines(NGraphRow(lane: 0, color: 0, edges: []), height: 26).isEmpty)
        #expect(NGraphModel.lines(NGraphRow(lane: 0, color: 0, edges: [0, 1, 1]), height: 26).isEmpty)
        #expect(NGraphModel.lines(NGraphRow(lane: 0, color: 0, edges: [0, 1, 1, 0, 2]), height: 26).count == 1)
    }

    @Test("a filtered log's row is one lane wide, with its node in the first lane and no lines")
    func nodeOnly() {
        let row = NGraphRow(lane: 2, color: 2, edges: [NGraphRow.pass, 0, 0, 0])
        let whole = look(row)
        let alone = look(row, nodeOnly: true)
        #expect(whole.size == CGSize(width: 46, height: 26))
        #expect(whole.node == CGPoint(x: 37, y: 13))
        #expect(whole.lines.count == 1)
        #expect(alone.size == CGSize(width: 18, height: 26))
        #expect(alone.node == CGPoint(x: 9, y: 13))
        #expect(alone.lines.isEmpty)
    }

    @Test("a row is as tall as the table's row height")
    func heights() {
        let row = NGraphRow(lane: 0, color: 0, edges: [])
        let heights = NRowHeight.allCases.map { look(row, rowHeight: $0).size.height }
        #expect(heights == [22, 24, 26, 28])
    }

    private func look(
        _ row: NGraphRow, rowHeight: NRowHeight = .relaxed, nodeOnly: Bool = false
    ) -> NCommitGraphLook {
        NCommitGraphLook(row: row, laneCount: 3, rowHeight: rowHeight, head: false, merge: false, nodeOnly: nodeOnly)
    }
}
