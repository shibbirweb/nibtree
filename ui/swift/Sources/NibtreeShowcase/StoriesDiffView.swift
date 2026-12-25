import AppKit
import NibtreeUI
import SwiftUI

/// A file's change in the three layouts, and one too long for its room, to scroll: both sides move as one.
struct DiffViewStory: View {
    private static let old = """
        const port = 3000;
        const host = "localhost";

        start(host, port);

        """
    private static let new = """
        const port = Number(env.PORT ?? 3000);
        const host = "0.0.0.0";

        start(host, port);
        log("ready");

        """
    private static let longOld = (1...400).map { "line \($0)" }.joined(separator: "\n")
    private static let longNew = (1...400).filter { $0 % 50 != 7 }
        .map { $0 % 40 == 0 ? "line \($0) changed\nand one more" : "line \($0)" }.joined(separator: "\n")

    @State private var layout = NDiffViewLayout.split
    @State private var isLong = false
    @State private var ratio = 0.5
    @State private var last = "Drag the line between the sides"

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NSegmented(
                    options: [
                        NSegmentedOption(value: NDiffViewLayout.split, label: "Side by side"),
                        NSegmentedOption(value: NDiffViewLayout.aligned, label: "Aligned"),
                        NSegmentedOption(value: NDiffViewLayout.inline, label: "Inline"),
                    ], value: $layout, label: "Layout")
                NStack(direction: .row, gap: .xs, align: .center) {
                    NSwitch(checked: $isLong, label: "Long file")
                    NText("Long file")
                }
                NText(last, tone: .dim)
            }
            NDiffView(
                original: isLong ? Self.longOld : Self.old, modified: isLong ? Self.longNew : Self.new,
                layout: layout, language: isLong ? .plain : .ts, height: .medium, label: "server.ts",
                sideLabels: NDiffSideLabels(original: "HEAD", modified: "Working tree"), ratio: $ratio,
                oncommitratio: { last = "Split at \(Int(($0 * 100).rounded()))%" })
            NDiffView(
                original: "one\ntwo", modified: "one\n2", height: .small, label: "With an extension",
                extensions: [
                    NCodeEditorExtension { text in
                        text.toolTip = "Added by an extension"
                        return { text.toolTip = nil }
                    },
                ])
        }
        .frame(width: 760)
    }
}
