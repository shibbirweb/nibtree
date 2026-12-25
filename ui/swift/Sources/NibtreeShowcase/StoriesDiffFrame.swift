import NibtreeUI
import SwiftUI

/// Two versions of a file in the frame: side by side or in one column, with a connector to stage or revert a change,
/// and a find bar over each side. Drag the line between the sides, or right-click a pane.
struct DiffFrameStory: View {
    private static let old = "const port = 3000;\nstart(port);\n"
    private static let new = "const port = Number(env.PORT ?? 3000);\nstart(port);\nlog('ready');\n"
    private static let ribbons = [
        NConnectorRibbon(index: 0, kind: .modified, aTop: 4, aBottom: 24, bTop: 4, bBottom: 24),
        NConnectorRibbon(index: 1, kind: .added, aTop: 44, aBottom: 44, bTop: 44, bBottom: 64),
    ]

    @State private var layout = NDiffFrameLayout.split
    @State private var connected = true
    @State private var finding = false
    @State private var ratio = 0.5
    @State private var last = "Press a change's button"

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NSegmented(
                    options: [
                        NSegmentedOption(value: NDiffFrameLayout.split, label: "Split"),
                        NSegmentedOption(value: NDiffFrameLayout.inline, label: "Inline"),
                    ], value: $layout, label: "Layout")
                toggle("Connector", $connected)
                toggle("Find", $finding)
                NText(last, tone: .dim)
            }
            NStack {
                NDiffFrame(
                    layout: layout, label: "server.ts",
                    sideLabels: NDiffSideLabels(original: "Index", modified: "Working tree"),
                    ribbons: connected ? Self.ribbons : nil, onapply: { last = "Stage change \($0 + 1)" },
                    applyTitle: "Stage this change", onrevert: { last = "Revert change \($0 + 1)" },
                    revertTitle: "Revert this change", ruler: true, ratio: $ratio,
                    oncommitratio: { last = "Split at \(Int(($0 * 100).rounded()))%" },
                    oncontextmenu: { _ in last = "Right click" }
                ) {
                    NCodeEditor(value: .constant(Self.old), language: .ts, readOnly: true, label: "Index")
                } modified: {
                    NCodeEditor(value: .constant(Self.new), language: .ts, readOnly: true, label: "Working tree")
                } findOriginal: {
                    if finding {
                        NFindBar(label: "Find in the index")
                    }
                } findModified: {
                    if finding {
                        NFindBar(label: "Find in the working tree")
                    }
                } overview: {
                    NStack(grow: true, surface: .alt) {}
                }
            }
            .frame(height: 240)
        }
        .frame(width: 760)
    }

    private func toggle(_ name: String, _ isOn: Binding<Bool>) -> some View {
        NStack(direction: .row, gap: .xs, align: .center) {
            NSwitch(checked: isOn, label: name)
            NText(name)
        }
    }
}
