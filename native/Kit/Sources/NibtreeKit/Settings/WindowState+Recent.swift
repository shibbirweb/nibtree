extension WindowState {
    /// Puts a folder that opened alone first among the recent ones (`addRecent` in `settings.svelte.ts`).
    mutating func rememberFolder(_ folderPath: String) {
        recentFolders = Self.putFirst(folderPath, of: recentFolders)
    }

    /// What is open now, to open it again at the next start. A workspace file and several folders are recent things
    /// too. No folders (Close Folder) lets the next start show the welcome screen (`rememberSession`).
    mutating func rememberSession(_ content: WindowContent) {
        lastSession = content.folderPaths
        lastSessionFile = content.workspaceFile
        isSessionRecorded = true
        if let file = content.workspaceFile {
            recentWorkspaceFiles = Self.putFirst(file, of: recentWorkspaceFiles)
        } else if content.folderPaths.count > 1 {
            recentWorkspaces = Self.putFirst(content.folderPaths, of: recentWorkspaces)
        }
    }

    /// Takes one thing off the list it is in (`removeRecent`, `removeRecentWorkspace`, `removeRecentWorkspaceFile`).
    public mutating func forgetRecent(_ content: WindowContent) {
        if let file = content.workspaceFile {
            recentWorkspaceFiles.removeAll { $0 == file }
        } else if content.folderPaths.count > 1 {
            recentWorkspaces.removeAll { $0 == content.folderPaths }
        } else {
            recentFolders.removeAll { [$0] == content.folderPaths }
        }
    }

    /// File > Open Recent > Clear Recent.
    public mutating func clearRecent() {
        recentFolders = []
        recentWorkspaces = []
        recentWorkspaceFiles = []
    }

    public var hasRecent: Bool {
        !recentFolders.isEmpty || !recentWorkspaces.isEmpty || !recentWorkspaceFiles.isEmpty
    }

    private static func putFirst<Entry: Equatable>(_ entry: Entry, of entries: [Entry]) -> [Entry] {
        Array(([entry] + entries.filter { $0 != entry }).prefix(mostRecent))
    }
}
