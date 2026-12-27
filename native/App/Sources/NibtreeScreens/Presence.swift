import AppKit
import NibtreeUI
import SwiftUI

/// How the app comes to the screen. With `NIBTREE_IN_BACKGROUND=1` in its environment it stays behind all others and
/// never takes the keyboard: it is tried by hand and by scripts through its MCP server while someone works.
@MainActor
public enum Presence {
    static let isInBackground = ProcessInfo.processInfo.environment["NIBTREE_IN_BACKGROUND"] == "1"

    static func show(_ window: NSWindow) {
        if isInBackground {
            // What someone copied stays in the clipboard.
            NCodePane.pasteboard = NSPasteboard(name: NSPasteboard.Name("app.nibtree.native.tried"))
            window.orderBack(nil)
        } else {
            window.makeKeyAndOrderFront(nil)
        }
    }

    public static func activate() {
        if !isInBackground {
            NSApplication.shared.activate()
        }
    }
}

/// What a window shows. In a window behind others macOS keeps the first click from it, but there the app is tried.
final class WindowContentView<Root: View>: NSHostingView<Root> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        Presence.isInBackground || super.acceptsFirstMouse(for: event)
    }
}
