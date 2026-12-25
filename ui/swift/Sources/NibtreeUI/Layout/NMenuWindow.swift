import AppKit
import SwiftUI

/// Tells an open menu which window it is in. A right click opens one also in a window behind, which has no keyboard, so
/// the window with the keyboard is not always the menu's.
struct NMenuWindow: NSViewRepresentable {
    let found: @MainActor (NSWindow) -> Void

    func makeNSView(context: Context) -> NMenuWindowView {
        let view = NMenuWindowView(frame: .zero)
        view.found = found
        return view
    }

    func updateNSView(_ view: NMenuWindowView, context: Context) {
        view.found = found
    }
}

final class NMenuWindowView: NSView {
    var found: (@MainActor (NSWindow) -> Void)?

    /// The pointer is for the views under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            found?(window)
        }
    }
}
