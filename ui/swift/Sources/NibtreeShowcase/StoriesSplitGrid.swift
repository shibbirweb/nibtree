import NibtreeUI
import SwiftUI

/// Three editor groups to split again: drag the lines, click a group to focus it, and change the look.
struct SplitGridStory: View {
    private struct Editor: NGridGroup {
        let id: String
        let name: String
        let rect: NGridRect
    }

    private static let width = 480.0
    private static let height = 260.0

    @State private var look = NSplitGridStyle.flat
    @State private var across = 0.5
    @State private var down = 0.5
    @State private var focused: String? = "cart"

    private var right: NGridRect { NGridRect(x: across, y: 0, width: 1 - across, height: 1) }

    private var editors: [Editor] {
        [
            Editor(id: "cart", name: "cart.ts", rect: NGridRect(x: 0, y: 0, width: across, height: 1)),
            Editor(id: "tax", name: "tax.ts", rect: NGridRect(x: across, y: 0, width: 1 - across, height: down)),
            Editor(
                id: "readme", name: "README.md",
                rect: NGridRect(x: across, y: down, width: 1 - across, height: 1 - down)),
        ]
    }

    private var splitters: [NGridSplitter] {
        [
            NGridSplitter(
                id: "across", direction: .right, rect: NGridRect(x: 0, y: 0, width: 1, height: 1), ratio: across),
            NGridSplitter(id: "down", direction: .down, rect: right, ratio: down),
        ]
    }

    var body: some View {
        NStack(gap: .sm) {
            NSegmented(
                options: [
                    NSegmentedOption(value: NSplitGridStyle.flat, label: "Flat"),
                    NSegmentedOption(value: NSplitGridStyle.rounded, label: "Rounded"),
                ], value: $look, label: "Look")
            NStack(gap: .none, surface: .alt) {
                NSplitGrid(
                    groups: editors, splitters: splitters, look: look, focused: focused,
                    onFocus: { focused = $0 }
                ) { editor, _ in
                    NEmptyState(title: editor.name, hint: editor.id == focused ? "The focused group" : "Click to focus")
                } splitter: { line in
                    handle(line)
                }
                .frame(width: Self.width, height: Self.height)
            }
        }
    }

    private func handle(_ line: NGridSplitter) -> some View {
        let length = line.direction == .right ? Self.width : Self.height
        return NResizeHandle(
            size: line.ratio * length, side: line.direction == .right ? .left : .top, preset: .pane,
            max: length * 0.85, min: length * 0.15, defaultSize: length / 2, label: "Resize the groups", inPanel: true,
            onresize: { size in
                if line.direction == .right {
                    across = size / length
                } else {
                    down = size / length
                }
            })
    }
}
