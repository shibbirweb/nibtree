import AppKit

/// How the app comes to the screen. With `NIBTREE_IN_BACKGROUND=1` in its environment it stays behind all others and
/// never takes the keyboard: it is tried by hand and by scripts through its MCP server while someone works.
@MainActor
public enum Presence {
    private static let isInBackground = ProcessInfo.processInfo.environment["NIBTREE_IN_BACKGROUND"] == "1"

    static func show(_ window: NSWindow) {
        if isInBackground {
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
