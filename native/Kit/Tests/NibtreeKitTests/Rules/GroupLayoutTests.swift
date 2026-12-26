import Testing

@testable import NibtreeKit

/// The cases of `groupLayout.test.ts`; reading a file is in `TabSessionTests`.
@Suite("Group layout")
struct GroupLayoutTests {
    /// 0 on the left; 1 above 2 on the right.
    private let grid = GroupLayout.group(0).splitting(0, with: 1, .right).splitting(1, with: 2, .down)

    @Test("splits a group, the new one taking the second side")
    func splits() {
        #expect(grid.groupIds == [0, 1, 2])
        #expect(
            grid.rects() == [
                0: GroupRect(width: 0.5), 1: GroupRect(x: 0.5, width: 0.5, height: 0.5),
                2: GroupRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            ])
        #expect(grid.splitting(9, with: 3, .down) == grid)
    }

    @Test("gives the room of a group that goes to the other side of its split")
    func keeps() {
        #expect(grid.keeping([0, 2])?.rects()[2] == GroupRect(x: 0.5, width: 0.5))
        #expect(grid.keeping([0, 1, 2]) == grid)
        #expect(grid.keeping([]) == nil)
    }

    @Test("moves one line by its path, inside the range")
    func ratios() {
        #expect(
            grid.settingRatio(0.25, at: "1").rects()[2] == GroupRect(x: 0.5, y: 0.25, width: 0.5, height: 0.75))
        #expect(grid.settingRatio(0.99, at: "").splitters().first?.ratio == 0.9)
        #expect(grid.settingRatio(0.3, at: "0") == grid)
        #expect(GroupLayout.clamped(.nan) == 0.5)
    }

    @Test("lists every line with the room it divides")
    func splitters() {
        #expect(
            grid.splitters() == [
                GroupSplitter(path: "", direction: .right, ratio: 0.5, rect: GroupRect()),
                GroupSplitter(path: "1", direction: .down, ratio: 0.5, rect: GroupRect(x: 0.5, width: 0.5)),
            ])
        #expect(GroupLayout.group(0).splitters().isEmpty)
        let line = grid.splitters()[0]
        #expect(line.length(width: 800, height: 600) == 800)
        #expect(GroupSplitter.least(of: 800) == 120)
        #expect(GroupSplitter.least(of: 90) == 45)
    }

    @Test("tells which way one group lies from another")
    func sides() {
        #expect(grid.side(from: 0, to: 1) == .right)
        #expect(grid.side(from: 1, to: 0) == .left)
        #expect(grid.side(from: 1, to: 2) == .down)
        #expect(grid.side(from: 2, to: 1) == .up)
        #expect(grid.side(from: 0, to: 7) == nil)
        #expect(grid.side(from: 1, to: 1) == nil)
    }

    @Test("puts groups side by side with one width")
    func row() {
        let rects = GroupLayout.row([0, 1, 2]).rects()
        #expect(abs((rects[1]?.x ?? 0) - 1.0 / 3) < 0.001)
        #expect(abs((rects[2]?.width ?? 0) - 1.0 / 3) < 0.001)
        #expect(GroupLayout.row([]) == .group(0))
    }
}
