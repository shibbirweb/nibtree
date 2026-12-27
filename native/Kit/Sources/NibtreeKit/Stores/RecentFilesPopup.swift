import Observation

/// The Recent Files popup while it is open (`src/lib/recentFiles/RecentFiles.svelte`).
@MainActor
@Observable
public final class RecentFilesPopup {
    public var query = ""
    public var editedOnly = false

    private let store: RecentFilesStore
    private let workspace: WorkspaceStore
    /// The file on the screen when it opened.
    private let shown: String?

    init(_ store: RecentFilesStore, shown: String?, workspace: WorkspaceStore) {
        self.store = store
        self.shown = shown
        self.workspace = workspace
    }

    public var rows: [SearchRow] {
        RecentFileRows.rows(store.list.files, in: workspace.folders, query: query, editedOnly: editedOnly)
    }

    /// The row to begin with, among `rows`.
    public func start(_ rows: [SearchRow]) -> SearchRow? {
        RecentFileRows.start(rows, shown: shown, query: query)
    }

    public var title: String { editedOnly ? "Recently Edited Files" : "Recent Files" }

    public var emptyText: String {
        if !SettingValues.trimmed(query).isEmpty {
            return "No recent files match"
        }
        return editedOnly ? "No edited files yet" : "No recent files yet. Files you open show up here."
    }

    public func remove(_ filePath: String) {
        store.remove(filePath)
    }
}
