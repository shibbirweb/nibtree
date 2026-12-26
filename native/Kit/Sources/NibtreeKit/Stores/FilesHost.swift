/// What the Files panel's operations need of their window.
@MainActor
public struct FilesHost {
    public var dialogs = WindowDialogs()
    /// Whether a drop asks before it moves (Settings, Layout).
    public var asksBeforeMoving: () -> Bool = { true }
    /// Puts a text on the clipboard of macOS; false when it did not take it.
    public var copyText: (String) -> Bool = { _ in false }
    /// Gives the tree the keyboard, after a question for example.
    public var focusTree: () -> Void = {}
    public var tabs = Tabs()

    /// The editor's tabs, which `TabsStore.serve` puts here.
    @MainActor
    public struct Tabs {
        /// The file in the editor.
        public var openedFile: () -> String? = { nil }
        /// The files with edits that are not saved which are one of these entries or lie in one.
        public var unsaved: (_ entryPaths: [String]) -> [String] = { _ in [] }
        public var follow: (_ moves: [WorkspacePaths.Move]) -> Void = { _ in }
        public var close: (_ entryPaths: [String]) -> Void = { _ in }

        public init() {}
    }

    public init() {}
}
