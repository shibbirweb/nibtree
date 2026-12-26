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

/// What is drawn in a long text, read from a picture: the editor's own numbers were right once while macOS drew
/// nothing.
@Suite("Code drawn", .serialized)
@MainActor
struct CodeDrawnTests {
    private func show(_ pane: NCodePane, _ language: NCodeLanguage = .plain, wrap: Bool = false) -> NSWindow {
        let host = NSHostingView(rootView: NCodeEditor(pane: pane, language: language, wrap: wrap, label: "Text"))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 500, height: 200)
        let shown = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        shown.isReleasedWhenClosed = false
        shown.contentView = host
        host.layoutSubtreeIfNeeded()
        return shown
    }

    /// The asked line alone is long, and the one after it is empty.
    private func expectTop(_ pane: NCodePane, line: Int, _ when: Comment) throws {
        let rows = pane.view.text.drawnRows()
        try #require(rows.count == 4, when)
        #expect(rows[0] > 100 && rows[1] == 0, when)
        #expect(rows[2] > 0 && rows[2] < rows[0] / 3, when)
        #expect(abs((pane.topLine ?? 0) - Double(line)) < 0.1, when)
    }

    @Test("the line that is drawn at the top is the one that was asked for", arguments: [200, 1500, 3000])
    func drawn(line: Int) throws {
        let words = (0..<4000).map { $0 == line ? "MMMMMMMMMMMMMMMMMMMMMMMMMMMMMM" : $0 == line + 1 ? "" : "a" }
        let pane = NCodePane(of: NCodeDocument(words.joined(separator: "\n")))
        let shown = show(pane)
        defer { shown.close() }
        pane.show(top: Double(line))
        try expectTop(pane, line: line, "after a jump")
        // Lines that come above it do not move it.
        pane.document.make([NCodeDocument.Edit(0..<0, "b\nb\n")])
        pane.view.layoutSubtreeIfNeeded()
        try expectTop(pane, line: line + 2, "after two lines above")
        pane.showEnd()
        pane.show(top: Double(line + 2))
        try expectTop(pane, line: line + 2, "after the end and back")
    }

    @Test("it is still that line once the colors came, which take back the layout of every line")
    func colored() async throws {
        let line = 1500
        let words = (0..<4000).map { index in
            index == line ? "const mark = \"MMMMMMMMMMMMMMMM\";" : index == line + 1 ? "" : "let a; //"
        }
        let pane = NCodePane(of: NCodeDocument(words.joined(separator: "\n")))
        let shown = show(pane, .ts)
        defer { shown.close() }
        pane.show(top: Double(line))
        let storage = pane.view.text.storage
        let plain = storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        for _ in 0..<200 where storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == plain {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor != plain)
        // What macOS does a moment later must not move it either.
        try await Task.sleep(for: .milliseconds(200))
        try expectTop(pane, line: line, "after the colors")
    }

    @Test("a long line that wraps leaves the ones under it at their places")
    func wrapped() throws {
        let words = (0..<2000).map { "\($0) " + String(repeating: "word ", count: 30) }
        let pane = NCodePane(of: NCodeDocument(words.joined(separator: "\n")))
        let shown = show(pane, wrap: true)
        defer { shown.close() }
        pane.show(top: 1000)
        #expect(abs((pane.topLine ?? 0) - 1000) < 0.1)
        #expect(pane.view.text.drawnRows().allSatisfy { $0 > 0 })
    }
}
