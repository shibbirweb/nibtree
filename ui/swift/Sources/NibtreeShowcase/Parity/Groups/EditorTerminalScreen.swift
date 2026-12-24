import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A TerminalScreen scenario's props, read in `EditorNode`'s init. `retry` stands for the handler, as in its web
    /// adapter. There is no `onready`: a picture cannot show an AppKit view.
    struct TerminalScreenProps: Sendable {
        let id: String?
        let height: NViewHeight
        let hidden: Bool
        let status: NTerminalScreenStatus
        let message, detail: String
        let ligatures, dropTarget: Bool
        let bell: Int
        let retry: Bool
        let children: [ResolvedNode]

        @MainActor
        var view: some View {
            NTerminalScreen(
                id: id, height: height, hidden: hidden, status: status, message: message, detail: detail,
                ligatures: ligatures, dropTarget: dropTarget, bell: bell, onretry: retry ? {} : nil
            ) {
                ScenarioChildren(nodes: children)
            }
        }
    }
}
