import NibtreeUI
import SwiftUI

/// The web story's merge of three small versions of a file. Press a chunk's button, drag a connector's edge, or
/// double-click it for even panes; the switch leaves the ribbons alone in narrow gaps.
struct MergeFrameStory: View {
    private static let left = "const port = 3000;\nstart(port);\n"
    private static let result = "const port = 8080;\nstart(port);\n"
    private static let right = "const port = 8080;\nstart(port);\nlog('ready');\n"
    /// The app measures these from its editors; fixed here.
    private static let leftRibbons = [
        NConnectorRibbon(index: 0, kind: .conflict, aTop: 4, aBottom: 24, bTop: 4, bBottom: 24)
    ]
    private static let rightRibbons = [
        NConnectorRibbon(index: 1, kind: .added, aTop: 44, aBottom: 44, bTop: 44, bBottom: 64)
    ]

    @State private var hasButtons = true
    @State private var split = NThreeSplit.even
    @State private var last = "Press a chunk's button"

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NStack(direction: .row, gap: .xs, align: .center) {
                    NSwitch(checked: $hasButtons, label: "Buttons")
                    NText("Buttons")
                }
                NText(last, tone: .dim)
            }
            NMergeFrame(
                label: "Merge server.ts",
                labels: NMergeLabels(left: "Yours: main", result: "Result", right: "Theirs: feature"),
                fileName: "server.ts", height: .medium, leftRibbons: Self.leftRibbons,
                rightRibbons: Self.rightRibbons,
                onapply: hasButtons ? { say("Apply", $0, $1) } : nil,
                onignore: hasButtons ? { say("Ignore", $0, $1) } : nil,
                split: $split, oncommitsplit: { last = "Split at \(percent($0.leftEnd)) and \(percent($0.rightStart))" }
            ) {
                editor(Self.left, label: "Yours")
            } result: {
                editor(Self.result, label: "Result")
            } right: {
                editor(Self.right, label: "Theirs")
            }
        }
        .frame(width: 860)
    }

    private func editor(_ text: String, label: String) -> some View {
        NCodeEditor(value: .constant(text), language: .ts, readOnly: true, label: label)
    }

    private func say(_ action: String, _ index: Int, _ side: NConnectorSide) {
        last = "\(action) chunk \(index + 1) from the \(side.rawValue)"
    }

    private func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }
}
