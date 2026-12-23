import AppKit

/// The open dialogs, popovers and menus of every window, the topmost last, so a key goes to the one on top only: what
/// the web does with its order in the page and `preventDefault`. Each one's watch enters it while it shows.
@MainActor
enum NOpenLayers {
    private struct Entry {
        weak var owner: AnyObject?
        weak var window: NSWindow?
        /// A dialog's layer; nil for a popover or a menu, which opens over whatever is there.
        let level: Double?
    }

    private static var entries: [Entry] = []

    /// Puts `owner` on top of the window's layers, but a dialog under the dialogs with a higher `level`: a form that
    /// opens while an urgent question shows is behind it.
    static func open(_ owner: AnyObject, in window: NSWindow, level: Double? = nil) {
        close(owner)
        let above = level.flatMap { level in
            entries.firstIndex { $0.window === window && ($0.level ?? 0) > level }
        }
        entries.insert(Entry(owner: owner, window: window, level: level), at: above ?? entries.endIndex)
    }

    static func close(_ owner: AnyObject) {
        entries.removeAll { $0.owner == nil || $0.owner === owner }
    }

    static func isTop(_ owner: AnyObject, in window: NSWindow) -> Bool {
        top(in: window) === owner
    }

    /// The topmost open layer of `window`, if any.
    static func top(in window: NSWindow) -> AnyObject? {
        entries.last { $0.window === window && $0.owner != nil }?.owner
    }
}
