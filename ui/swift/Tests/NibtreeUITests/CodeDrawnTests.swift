import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

extension NCodeEditorText {
    /// The letters' pixels in each of the first four rows of a picture of what is in view: what a person sees, not
    /// where the editor says that its lines are.
    func drawnRows() -> [Int] {
        let visible = visibleRect
        guard let picture = bitmapImageRepForCachingDisplay(in: visible) else {
            return []
        }
        cacheDisplay(in: visible, to: picture)
        let scale = CGFloat(picture.pixelsHigh) / visible.height
        let height = NCodeEditorLook.line.height
        guard let ground = picture.colorAt(x: picture.pixelsWide - 2, y: picture.pixelsHigh - 2) else {
            return []
        }
        return (0..<4).map { row in
            var count = 0
            let (top, bottom) = (Int(CGFloat(row) * height * scale), Int(CGFloat(row + 1) * height * scale))
            for y in stride(from: top, to: bottom, by: 2) {
                for x in stride(from: 0, to: picture.pixelsWide - 2, by: 4)
                where picture.colorAt(x: x, y: y) != ground {
                    count += 1
                }
            }
            return count
        }
    }
}

/// What is drawn in a long text, read from a picture.
@Suite("Code drawn", .serialized)
@MainActor
struct CodeDrawnTests {
    @Test("the line that is drawn at the top is the one that was asked for", arguments: [1500, 3000])
    func drawn(line: Int) async throws {
        // The asked line alone is long, and the one after it is empty.
        let words = (0..<4000).map { $0 == line ? "MMMMMMMMMMMMMMMMMMMMMMMMMMMMMM" : $0 == line + 1 ? "" : "a" }
        let pane = NCodePane(of: NCodeDocument(words.joined(separator: "\n")))
        let host = NSHostingView(rootView: NCodeEditor(pane: pane, label: "Text"))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 200)
        let shown = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        shown.isReleasedWhenClosed = false
        shown.contentView = host
        defer { shown.close() }
        host.layoutSubtreeIfNeeded()
        pane.show(top: Double(line))
        let rows = pane.view.text.drawnRows()
        try #require(rows.count == 4)
        #expect(rows[0] > 100)
        #expect(rows[1] == 0)
        #expect(rows[2] > 0 && rows[2] < rows[0] / 5)
        // Lines that come above it do not move it.
        pane.document.make([NCodeDocument.Edit(0..<0, "b\nb\n")])
        pane.view.layoutSubtreeIfNeeded()
        let moved = pane.view.text.drawnRows()
        try #require(moved.count == 4)
        #expect(moved[0] > 100 && moved[1] == 0)
        #expect(abs((pane.topLine ?? 0) - Double(line + 2)) < 0.1)
    }
}
