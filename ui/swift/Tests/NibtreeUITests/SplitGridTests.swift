import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// ui/web logic/splitGrid.ts: where the groups and the splitters go, and what a press lands on.
@Suite("SplitGrid")
struct SplitGridTests {
    private static let size = CGSize(width: 400, height: 200)
    private static let left = NGridRect(x: 0, y: 0, width: 0.5, height: 1)
    private static let topRight = NGridRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
    private static let bottomRight = NGridRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
    private static let across = NGridSplitter(
        id: "across", direction: .right, rect: NGridRect(x: 0, y: 0, width: 1, height: 1), ratio: 0.5)
    private static let down = NGridSplitter(
        id: "down", direction: .down, rect: NGridRect(x: 0.5, y: 0, width: 0.5, height: 1), ratio: 0.5)

    private func plan(_ look: NSplitGridStyle) -> NSplitGridPlan {
        NSplitGridPlan(
            groups: [Self.left, Self.topRight, Self.bottomRight], splitters: [Self.across, Self.down],
            gapHalf: look.gapHalf)
    }

    @Test("knows which edges touch another group")
    func edges() {
        let left = NGridEdges(of: Self.left)
        #expect(!left.left && !left.top && left.right && !left.bottom)
        let bottomRight = NGridEdges(of: Self.bottomRight)
        #expect(bottomRight.left && bottomRight.top && !bottomRight.right && !bottomRight.bottom)
    }

    @Test("fractions that add up to almost 1 still touch the area's edge")
    func roundedFractions() {
        let edges = NGridEdges(of: NGridRect(x: 0.00001, y: 0, width: 0.99997, height: 1))
        #expect(!edges.left && !edges.right)
    }

    @Test("flat groups touch each other")
    func flat() {
        let plan = plan(.flat)
        #expect(plan.box(of: 0, in: Self.size) == CGRect(x: 0, y: 0, width: 200, height: 200))
        #expect(plan.box(of: 2, in: Self.size) == CGRect(x: 200, y: 100, width: 200, height: 100))
    }

    @Test("rounded groups keep half a gap on inner edges only")
    func rounded() {
        let plan = plan(.rounded)
        let half = GMAppShellTokens.panelGap / 2
        #expect(plan.box(of: 0, in: Self.size) == CGRect(x: 0, y: 0, width: 200 - half, height: 200))
        #expect(
            plan.box(of: 1, in: Self.size) == CGRect(x: 200 + half, y: 0, width: 200 - half, height: 100 - half))
    }

    @Test("a group smaller than its gaps has no size, never less")
    func tiny() {
        let box = plan(.rounded).box(of: 1, in: CGSize(width: 2, height: 2))
        #expect(box.width == 0)
        #expect(box.height == 0)
    }

    @Test("only a flat group's lines take room from its content")
    func insets() {
        let flat = NSplitGridStyle.flat.insets(of: Self.bottomRight)
        #expect(flat.top == 1 && flat.leading == 1 && flat.bottom == 0 && flat.trailing == 0)
        let first = NSplitGridStyle.flat.insets(of: Self.left)
        #expect(first.top == 0 && first.leading == 0)
        let rounded = NSplitGridStyle.rounded.insets(of: Self.bottomRight)
        #expect(rounded.top == 0 && rounded.leading == 0)
    }

    @Test("places a splitter across its split")
    func splitters() {
        let top = NGridRect(x: 0, y: 0, width: 1, height: 0.5)
        let right = NGridSplitter(id: "a", direction: .right, rect: top, ratio: 0.25)
        let down = NGridSplitter(id: "b", direction: .down, rect: top, ratio: 0.5)
        let plan = plan(.flat)
        #expect(plan.line(of: right, in: Self.size) == CGRect(x: 100, y: 0, width: 0, height: 100))
        #expect(plan.line(of: down, in: Self.size) == CGRect(x: 0, y: 50, width: 400, height: 0))
    }

    @Test("a press lands on the group under it, but not in a gap or on a handle")
    func presses() {
        let flat = plan(.flat)
        #expect(flat.group(at: CGPoint(x: 10, y: 10), in: Self.size, handles: true) == 0)
        #expect(flat.group(at: CGPoint(x: 300, y: 150), in: Self.size, handles: true) == 2)
        #expect(flat.group(at: CGPoint(x: 201, y: 50), in: Self.size, handles: true) == nil)
        #expect(flat.group(at: CGPoint(x: 201, y: 50), in: Self.size, handles: false) == 1)
        #expect(flat.group(at: CGPoint(x: 300, y: 101), in: Self.size, handles: true) == nil)
        #expect(plan(.rounded).group(at: CGPoint(x: 201, y: 50), in: Self.size, handles: false) == nil)
    }
}

/// A grid in the app shell, whose size the app asks for.
@Suite("SplitGrid in a shell")
@MainActor
struct SplitGridShellTests {
    private struct Cell: NGridGroup {
        let id = "a"
        let rect = NGridRect(x: 0, y: 0, width: 1, height: 1)
    }

    private final class Seen {
        var size = CGSize.zero
    }

    @Test("a measured grid still takes all the room, or the editors are blank", arguments: NAppShellStyle.allCases)
    func measured(look: NAppShellStyle) async throws {
        let seen = Seen()
        let grid = NSplitGrid(groups: [Cell()], onFocus: { _ in }) { _, _ in Color.red }
            .nibtreeMeasured { seen.size = $0 }
        let host = NSHostingView(rootView: NAppShell(look: look, editor: { grid }))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 600, height: 300)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        for _ in 0..<50 where seen.size == .zero {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(seen.size.width > 500 && seen.size.height > 250)
    }
}
