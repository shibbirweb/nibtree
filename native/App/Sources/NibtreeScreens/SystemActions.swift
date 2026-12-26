import AppKit

/// What the app asks of Finder and the clipboard. A test puts its own here, so that none touches the ones of whoever
/// runs it.
@MainActor
enum SystemActions {
    /// Shows a file or folder in Finder; false when it is not there.
    static var reveal: @MainActor (String) -> Bool = { path in
        guard FileManager.default.fileExists(atPath: path) else {
            return false
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        return true
    }

    /// Puts a text on the clipboard; false when it did not take it.
    static var copy: @MainActor (String) -> Bool = { text in
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
    }
}
