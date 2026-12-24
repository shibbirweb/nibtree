import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A TerminalView scenario's props, read in `EditorNode`'s init. `output` is what a shell wrote, by lines, and
    /// `retry` stands for the handler, as in its web adapter. Without `onready` a canvas draws the terminal, as a
    /// picture cannot show an AppKit view.
    struct TerminalViewProps: Sendable {
        let output: String
        let label: String
        let height: NViewHeight
        let status: NTerminalScreenStatus
        let message, detail: String
        let textSize: NTerminalTextSize
        let ligatures, dropTarget: Bool
        let bell: Int
        let retry: Bool
        let children: [ResolvedNode]

        @MainActor
        var view: some View {
            NTerminalView(
                label: label, height: height, status: status, message: message, detail: detail, textSize: textSize,
                ligatures: ligatures, dropTarget: dropTarget, bell: bell, onretry: retry ? {} : nil
            ) {
                ScenarioChildren(nodes: children)
            }
            .terminal(terminal)
        }

        @MainActor
        private var terminal: NTerminal {
            let terminal = NTerminal()
            terminal.write(output.replacingOccurrences(of: "\n", with: "\r\n"))
            return terminal
        }
    }
}
