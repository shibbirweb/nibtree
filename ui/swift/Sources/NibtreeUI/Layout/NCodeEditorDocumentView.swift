import AppKit
import SwiftUI

/// Shows a document's text view, which stays when this goes.
struct NCodeDocumentMount: NSViewRepresentable {
    let document: NCodeDocument
    let props: NCodeEditorProps

    func makeNSView(context: Context) -> NCodeDocumentHost {
        let host = NCodeDocumentHost()
        host.hold(document.view)
        return host
    }

    func updateNSView(_ host: NCodeDocumentHost, context: Context) {
        host.hold(document.view)
        document.view.show(props, palette: context.environment.nibtreePalette)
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

    func hold(_ next: NCodeEditorView) {
        guard next.superview !== self else {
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
