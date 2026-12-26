/// The window book of the core: Swift owns the real windows and tells it what happens to them. The core saves what the
/// next start brings back, and sends the events about a folder to the windows that show it.
extension CoreClient {
    /// The windows to make at the start, `main` first. With a folder on the command line only that one.
    public func restoreWindows(screens: [WindowBounds], launchFolder: Bool) async throws -> [WindowStart] {
        try await call("native_window_restore", ["screens": screens, "launchFolder": launchFolder])
    }

    /// A new window near the one that asks, or the one that shows the same already.
    public func openWindow(_ content: WindowContent, from windowLabel: String) async throws -> WindowOpened {
        try await call("native_window_open", Self.arguments(content), window: windowLabel)
    }

    /// The other window that shows this already.
    public func windowOwner(of content: WindowContent, besides windowLabel: String) async throws -> String? {
        let owner: JSONValue = try await call("native_window_owner", Self.arguments(content), window: windowLabel)
        return owner.text
    }

    /// What a window shows from now on.
    public func windowShown(_ content: WindowContent, title: String, window: String) async throws {
        let arguments = Self.arguments(content).adding(title, as: "title")
        try await call("native_window_shown", arguments, window: window)
    }

    public func windowMoved(to bounds: WindowBounds, window: String) async throws {
        try await call("native_window_moved", ["bounds": bounds], window: window)
    }

    public func windowFocused(_ windowLabel: String) async throws {
        try await call("native_window_focused", window: windowLabel)
    }

    /// Before `releaseWindow`, which frees what the window had.
    public func windowClosed(_ windowLabel: String) async throws {
        try await call("native_window_closed", window: windowLabel)
    }

    /// The app ends: the windows open now come back at the next start. Nothing changes that after this call.
    public func windowsQuit() async throws {
        try await call("native_window_quit")
    }

    private static func arguments(_ content: WindowContent) -> CoreArguments {
        ["folderPaths": content.folderPaths, "workspaceFile": content.workspaceFile]
    }
}
