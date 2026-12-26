import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// Stack behavior the parity pictures cannot show: whether a scrolling region gets a scroll view.
@Suite("Stack")
@MainActor
struct StackTests {
    private func hosted(_ view: some View, width: Double, height: Double) -> NSView {
        let host = NSHostingView(rootView: view.frame(width: width, height: height, alignment: .topLeading))
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        host.layoutSubtreeIfNeeded()
        return host
    }

    private func hasScrollView(_ view: NSView) -> Bool {
        view is NSScrollView || view.subviews.contains { hasScrollView($0) }
    }

    private func rows(_ count: Int) -> some View {
        NStack(gap: .xs, grow: true, scroll: .y) {
            ForEach(0..<count, id: \.self) { row in
                NText("Row \(row)")
            }
        }
    }

    @Test("a scroll region that fits draws as a plain stack")
    func fitsWithoutScrollView() {
        #expect(!hasScrollView(hosted(rows(2), width: 200, height: 300)))
    }

    @Test("a scroll region taller than its space scrolls")
    func overflowScrolls() {
        #expect(hasScrollView(hosted(rows(40), width: 200, height: 100)))
    }

    @Test("a page is at most as wide as its preset, and as wide as the room in a narrow one")
    func maxWidth() {
        let page = NStack(maxWidth: .page) { NText("Customize") }
        let width = { (room: CGFloat) in
            NSHostingController(rootView: page).sizeThatFits(in: CGSize(width: room, height: 100)).width
        }
        #expect(width(1000) == GMViewWidth.page)
        #expect(width(300) == 300)
    }

    @Test("a long text in the growing part of a row does not make the row wider than its room")
    func longText() {
        let long = String(repeating: "a-long-name-", count: 60)
        let row = NStack(direction: .row, gap: .md) {
            NText("Side")
            NStack(gap: .none, grow: true) {
                NText(long, truncate: true)
            }
        }
        let size = NSHostingController(rootView: row).sizeThatFits(in: CGSize(width: 300, height: 100))
        #expect(size.width == 300)
    }

    @Test("a list under a toolbar scrolls in the room of a whole window")
    func window() {
        let screen = { (count: Int) in
            NStack(gap: .none) {
                NText("Title")
                NStack(direction: .row, gap: .none, grow: true) {
                    NStack(gap: .none, grow: true) {
                        NText("Search")
                        rows(count)
                    }
                }
            }
            .windowHeight()
        }
        #expect(!hasScrollView(hosted(screen(3), width: 200, height: 200)))
        #expect(hasScrollView(hosted(screen(40), width: 200, height: 200)))
    }

    @Test("a wrapping row breaks before the child that has no room, and keeps one that is too wide")
    func breaks() {
        #expect(NWrapLayout.breaks(widths: [40, 40, 40], spacing: 10, room: 90) == [0..<2, 2..<3])
        #expect(NWrapLayout.breaks(widths: [40, 40], spacing: 10, room: 89) == [0..<1, 1..<2])
        #expect(NWrapLayout.breaks(widths: [200, 10], spacing: 10, room: 90) == [0..<1, 1..<2])
        #expect(NWrapLayout.breaks(widths: [], spacing: 10, room: 90).isEmpty)
    }

    private func height(_ view: some View, width: CGFloat) -> CGFloat {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 1000)).height
    }

    @Test("a wrapping row gets taller when it gets narrow, and so does an empty state with one")
    func wraps() {
        let row = NStack(direction: .row, wrap: true) {
            Color.red.frame(width: 80, height: 20)
            Color.red.frame(width: 80, height: 20)
        }
        #expect(height(row, width: 200) == 20)
        #expect(height(row, width: 100) == 40 + NSpacing.md.points)
        let empty = NEmptyState(title: "Nothing", variant: .panel) { row }
        #expect(height(empty, width: 130) > height(empty, width: 400) + 20)
    }

    @Test("a step holds at its width and under it, and never without a responsive bar")
    func steps() {
        #expect([219, 220, 320, 480, 600].map { NPanelSize(width: $0) } == [.tiny, .narrow, .compact, .medium, .wide])
        #expect(NNarrowStep.narrow.holds(for: .tiny))
        #expect(NNarrowStep.narrow.holds(for: .narrow))
        #expect(!NNarrowStep.narrow.holds(for: .compact))
        #expect(!NNarrowStep.medium.holds(for: nil))
    }

    /// A responsive row whose second child is a red box that steps aside, and how much red the row shows.
    private func redWidth(_ width: CGFloat) async throws -> Int {
        let row = NStack(direction: .row, gap: .none, responsive: true) {
            NStack(gap: .none, hideAt: .narrow) {
                Color(red: 1, green: 0, blue: 0).frame(width: 50, height: 10)
            }
        }
        let host = hosted(row, width: width, height: 10)
        // In a window, as a view without one takes no changes. The bar tells its width after it is laid out.
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        host.layoutSubtreeIfNeeded()
        let picture = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)
        let middle = picture.pixelsHigh / 2
        return (0..<picture.pixelsWide).filter { x in
            picture.colorAt(x: x, y: middle).map { $0.alphaComponent > 0.5 && $0.redComponent > 0.8 } ?? false
        }.count
    }

    @Test("something with `hideAt` goes in a narrow bar and stays in a wide one")
    func hides() async throws {
        #expect(try await redWidth(400) > 0)
        #expect(try await redWidth(300) == 0)
    }
}
