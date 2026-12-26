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

    /// What the editor's tabs have to do with files that change their place. The tabs come with part 16; until then
    /// only the file in the editor follows.
    @MainActor
    public struct Tabs {
        /// The files with edits that are not saved which are one of these entries or lie in one.
        public var unsaved: (_ entryPaths: [String]) -> [String] = { _ in [] }
        public var follow: (_ moves: [WorkspacePaths.Move]) -> Void = { _ in }
        public var close: (_ entryPaths: [String]) -> Void = { _ in }

        public init() {}
    }

    public init() {}
}
