import NibtreeUI
import SwiftUI

/// The web story's two connectors between code, one to apply or ignore and one to stage or revert, and the narrow
/// one without buttons whose ribbons fade from red to green.
struct MergeConnectorStory: View {
    private static let ribbons = [
        NConnectorRibbon(index: 0, kind: .modified, aTop: 4, aBottom: 22, bTop: 4, bBottom: 22),
        NConnectorRibbon(index: 1, kind: .conflict, aTop: 40, aBottom: 76, bTop: 30, bBottom: 48),
        NConnectorRibbon(index: 2, kind: .added, aTop: 100, aBottom: 136, bTop: 70, bBottom: 70),
    ]
    private static let lines = (1...8).map { "line \($0)" }.joined(separator: "\n")

    @State private var last = "Press a chunk's button"

    var body: some View {
        NStack(gap: .md) {
            NText(last, tone: .dim)
            NCard(label: "Connector") {
                between {
                    NMergeConnector(
                        ribbons: Self.ribbons, side: .left, onApply: { last = "Apply chunk \($0 + 1)" },
                        onIgnore: { last = "Ignore chunk \($0 + 1)" })
                }
            }
            NCard(label: "Stage and revert") {
                between {
                    NMergeConnector(
                        ribbons: Self.ribbons, side: .right, onApply: { last = "Stage chunk \($0 + 1)" },
                        onRevert: { last = "Revert chunk \($0 + 1)" }, applyTitle: "Stage this change",
                        revertTitle: "Revert this change")
                }
            }
            NCard(label: "Old to new") {
                between {
                    NMergeConnector(ribbons: Self.ribbons, side: .left, colors: .oldToNew)
                }
            }
        }
        .frame(width: 420)
    }

    private func between(@ViewBuilder _ connector: () -> some View) -> some View {
        NStack(direction: .row, align: .stretch) {
            NCodeView(source: Self.lines, copy: false)
            connector()
            NCodeView(source: Self.lines, copy: false)
        }
    }
}
