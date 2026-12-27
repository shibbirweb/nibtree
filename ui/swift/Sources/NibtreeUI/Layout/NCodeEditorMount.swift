import AppKit
import NibtreeCode
import SwiftUI

/// The props of an editor's last body that its view needs.
struct NCodeEditorProps {
    let value: String
    let language: NCodeLanguage
    let readOnly: Bool
    let lineNumbers: Bool
    let wrap: Bool
    let label: String
    let extensions: [NCodeEditorExtension]
    /// Nil when nobody asks for the text with each edit.
    let onedit: (@MainActor (String) -> Void)?
}

/// The live editor: a macOS text view in a scroll view, beside its line numbers.
struct NCodeEditorMount: NSViewRepresentable {
    let props: NCodeEditorProps
    let height: CGFloat?
    let takesKeyboard: Bool

    func makeNSView(context: Context) -> NCodeEditorView {
        let view = NCodeEditorView(props: props, palette: context.environment.nibtreePalette)
        view.wantsKeyboard = takesKeyboard
        view.growsWithCode = height == nil
        return view
    }

    func updateNSView(_ view: NCodeEditorView, context: Context) {
        view.growsWithCode = height == nil
        view.show(props, palette: context.environment.nibtreePalette)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NCodeEditorView, context: Context) -> CGSize? {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = height ?? proposal.height.flatMap { $0.isFinite ? $0 : nil }
        if let width, let height {
            return CGSize(width: width, height: height)
        }
        // Lays out all of the code, so only when it is asked for.
        let content = nsView.contentSize
        return CGSize(width: width ?? content.width, height: height ?? content.height)
    }

    static func dismantleNSView(_ view: NCodeEditorView, coordinator: ()) {
        view.close()
    }
}
