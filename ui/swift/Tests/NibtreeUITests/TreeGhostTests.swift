import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

extension Windowed {
    /// The label of a drag in a real window: a panel around the tree must not cut it off. The drag is made by the
    /// tree's own dragger; no event is sent.
    @Suite("Tree drag label", .timeLimit(.minutes(1)))
    @MainActor
    struct TreeGhostTests {
        private struct Entry: NTreeNode {
            let id: String
            var label: String { id }
            var children: [Entry]?
        }

        private static let entries = [
            Entry(id: "folder", children: []), Entry(id: "a file with a long name.ts"), Entry(id: "b.ts"),
        ]
        private static let panel: CGFloat = 120

        /// A tree in a narrow panel that clips, with room beside it.
        private func window(_ tree: NTreeControl) -> FrontWindow {
            FrontWindow.showing(
                HStack(spacing: 0) {
                    NTree(nodes: Self.entries, label: "Files", draggable: true)
                        .control(tree)
                        .frame(width: Self.panel)
                        .clipped()
                    Color.white
                })
        }

        /// The pixels of the window right of the panel.
        private func beside(_ window: FrontWindow) throws -> Data {
            let content = try #require(window.contentView)
            content.layoutSubtreeIfNeeded()
            let room = CGRect(
                x: Self.panel + 1, y: 0, width: content.bounds.width - Self.panel - 1, height: content.bounds.height)
            let picture = try #require(content.bitmapImageRepForCachingDisplay(in: room))
            content.cacheDisplay(in: room, to: picture)
            return try #require(picture.tiffRepresentation)
        }

        @Test("shows beside the panel that holds the tree, and goes with the drag")
        func overPanels() async throws {
            let tree = NTreeControl()
            let window = window(tree)
            defer { window.leave() }
            try await window.settle()
            let before = try beside(window)
            let dragger = try #require(tree.dragger)
            let row = { (index: CGFloat) in
                CGPoint(x: 100, y: GMTreeTokens.paddingY + (index + 0.5) * GMTreeTokens.rowHeight)
            }
            dragger.moved(from: row(1), to: row(0), modifiers: [])
            #expect(dragger.drag?.target == .folder("folder"))
            try await window.settle()
            #expect(try beside(window) != before)
            #expect(dragger.escape())
            try await window.settle()
            #expect(try beside(window) == before)
        }

        @Test("a drag from outside is heard at a spot of the tree, and has no label")
        func outside() async throws {
            let tree = NTreeControl()
            let window = window(tree)
            defer { window.leave() }
            try await window.settle()
            let before = try beside(window)
            tree.dragFromOutside(at: CGPoint(x: 60, y: GMTreeTokens.paddingY + 4), ids: ["/tmp/new.ts"])
            try await window.settle()
            #expect(try beside(window) == before)
            #expect(tree.endOutsideDrag() == .folder("folder"))
            tree.dragFromOutside(at: CGPoint(x: Self.panel + 50, y: 20), ids: ["/tmp/new.ts"])
            #expect(tree.endOutsideDrag() == nil)
        }
    }
}
