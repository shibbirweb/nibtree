import AppKit
import SwiftUI

/// Shows a pane's text view, which stays when this goes.
struct NCodeDocumentMount: NSViewRepresentable {
    let pane: NCodePane
    let props: NCodeEditorProps

    func makeNSView(context: Context) -> NCodeDocumentHost {
        let host = NCodeDocumentHost()
        host.hold(pane)
        return host
    }

    func updateNSView(_ host: NCodeDocumentHost, context: Context) {
        guard !pane.isClosed else {
            return
        }
        host.hold(pane)
        pane.view.show(props, palette: context.environment.nibtreePalette)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NCodeDocumentHost, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions()
        return CGSize(width: size.width.isFinite ? size.width : 10, height: size.height.isFinite ? size.height : 10)
    }

    static func dismantleNSView(_ host: NCodeDocumentHost, coordinator: ()) {
        host.letGo()
    }
}

/// The place of a text view that other editors show later: SwiftUI throws this one away, never the text view.
final class NCodeDocumentHost: NSView {
    private weak var editor: NCodeEditorView?

    override var isFlipped: Bool { true }

    func hold(_ pane: NCodePane) {
        let next = pane.view
        // A closed one may still be asked for by an editor that goes too.
        guard !pane.isClosed, next.superview !== self else {
            return
        }
        letGo()
        editor = next
        next.frame = bounds
        addSubview(next)
        needsLayout = true
    }

    /// Another one may hold it already.
    func letGo() {
        if let editor, editor.superview === self {
            editor.removeFromSuperview()
        }
        editor = nil
    }

    override func layout() {
        super.layout()
        if let editor, editor.superview === self, editor.frame != bounds {
            editor.frame = bounds
        }
    }
}
