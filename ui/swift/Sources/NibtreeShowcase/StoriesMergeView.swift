import AppKit
import NibtreeUI
import SwiftUI

/// The web story's merge, with buttons that work: Apply takes a side's lines into the result, Ignore drops the chunk.
/// The long file scrolls, all three panes as one.
struct MergeViewStory: View {
    private static let left = "title: Store\ncolor: blue\nitems: 12\nfooter: on\n"
    private static let right = "title: Storefront\ncolor: green\nitems: 12\n"
    private static let start = "title: Store\ncolor: ?\nitems: 12\nfooter: on\n"
    private static let chunks = [
        NMergeChunk(kind: .modified, left: 0..<1, result: 0..<1, right: 0..<1),
        NMergeChunk(kind: .conflict, left: 1..<2, result: 1..<2, right: 1..<2),
        NMergeChunk(kind: .deleted, left: 3..<4, result: 3..<4, right: 3..<3),
    ]
    private static let longLeft = (1...400).map { $0 % 25 == 3 ? "line \($0), yours" : "line \($0)" }
        .joined(separator: "\n")
    private static let longStart = (1...400).map { "line \($0)" }.joined(separator: "\n")
    private static let longRight = (1...400).map { $0 % 25 == 9 ? "line \($0), theirs" : "line \($0)" }
        .joined(separator: "\n")
    private static let longChunks = (0..<400).filter { [3, 9].contains(($0 + 1) % 25) }.map { line in
        let lines = line..<(line + 1)
        return NMergeChunk(kind: .modified, left: lines, result: lines, right: lines)
    }

    @State private var isLong = false
    @State private var result = Self.start
    @State private var chunks = Self.chunks
    @State private var longResult = Self.longStart
    @State private var last = "Nothing applied yet"

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NStack(direction: .row, gap: .xs, align: .center) {
                    NSwitch(checked: $isLong, label: "Long file")
                    NText("Long file")
                }
                NButton("Start again") { reset() }
                NText(last, tone: .dim)
            }
            if isLong {
                NMergeView(
                    left: Self.longLeft, result: $longResult, right: Self.longRight, chunks: Self.longChunks,
                    label: "list.txt", onapply: { say("Apply", $0, $1) }, onignore: { say("Ignore", $0, $1) })
                    .frame(height: 360)
            } else {
                NMergeView(
                    left: Self.left, result: $result, right: Self.right, chunks: chunks, fileName: "settings.yml",
                    height: .large, label: "settings.yml", onapply: apply, onignore: ignore)
            }
            NMergeView(
                left: "one\n", right: "two\n", chunks: [], height: .small, label: "With an extension",
                extensions: [
                    NCodeEditorExtension { text in
                        text.toolTip = "Added by an extension"
                        return { text.toolTip = nil }
                    },
                ])
        }
        .frame(width: 900)
    }

    private func reset() {
        (result, chunks, longResult, last) = (Self.start, Self.chunks, Self.longStart, "Nothing applied yet")
    }

    private func apply(_ index: Int, _ side: NConnectorSide) {
        guard chunks.indices.contains(index) else {
            return
        }
        say("Apply", index, side)
        let chunk = chunks[index]
        let source = (side == .left ? Self.left : Self.right).components(separatedBy: "\n")
        let taken = source[side == .left ? chunk.left : chunk.right]
        var lines = result.components(separatedBy: "\n")
        // What was typed since may have left fewer lines.
        let place = chunk.result.clamped(to: 0..<lines.count)
        lines.replaceSubrange(place, with: taken)
        result = lines.joined(separator: "\n")
        let shift = taken.count - place.count
        chunks.remove(at: index)
        for later in chunks.indices.dropFirst(index) {
            let next = chunks[later]
            let moved = (next.result.lowerBound + shift)..<(next.result.upperBound + shift)
            chunks[later] = NMergeChunk(kind: next.kind, left: next.left, result: moved, right: next.right)
        }
    }

    private func ignore(_ index: Int, _ side: NConnectorSide) {
        guard chunks.indices.contains(index) else {
            return
        }
        say("Ignore", index, side)
        chunks.remove(at: index)
    }

    private func say(_ action: String, _ index: Int, _ side: NConnectorSide) {
        last = "\(action) chunk \(index + 1) from the \(side.rawValue)"
    }
}
