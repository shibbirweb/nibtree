import Observation

/// Recent Files of the open workspace (`src/lib/recentFiles/recentFilesStore.svelte.ts`), kept in `state.json`. It
/// follows the editor: the file on the screen goes to the top, one with unsaved edits counts as edited. While the
/// setting is off it is empty, and what was saved stays as it is.
@MainActor
@Observable
public final class RecentFilesStore {
    public private(set) var list = RecentFileList()

    private let workspace: WorkspaceStore
    private let tabs: TabsStore
    private let settings: SettingsStore
    /// What was looked at last.
    @ObservationIgnored private var last = Screen()

    /// What the window shows, as far as the list goes.
    private struct Screen: Equatable {
        /// Nil also while the setting is off, or the saved lists were not read yet.
        var workspaceId: String?
        var shown: PathKey?
        var dirty: Set<PathKey> = []
    }

    public init(tabs: TabsStore) {
        self.tabs = tabs
        workspace = tabs.workspace
        settings = tabs.settings
        follow()
    }

    var isOn: Bool { settings.preferences[Preferences.recentFiles] }

    /// Whether the list has the tab that shows on top. It follows a moment later, and a scene opens tabs faster.
    public var isUpToDate: Bool {
        guard isOn, settings.isLoaded, let shown = tabs.shownFile, isInWorkspace(shown) else {
            return true
        }
        return list.files.first?.key == PathKey(shown)
    }

    private func follow() {
        let now = withObservationTracking {
            look()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.follow()
            }
        }
        if now != last {
            let before = last
            last = now
            take(now, after: before)
        }
    }

    private func look() -> Screen {
        guard isOn, settings.isLoaded, let workspaceId = workspace.workspace?.id else {
            return Screen()
        }
        return Screen(
            workspaceId: workspaceId, shown: tabs.shownFile.map { PathKey($0) },
            dirty: Set(tabs.all.filter(\.isDirty).map(\.key)))
    }

    private func take(_ now: Screen, after before: Screen) {
        let isOther = now.workspaceId != before.workspaceId
        if isOther {
            list = now.workspaceId.flatMap { settings.state.recentFiles[$0] } ?? RecentFileList()
        }
        guard now.workspaceId != nil else {
            return
        }
        change { list in
            // A file of another workspace, whose tab is still there, does not join.
            if let shown = now.shown, isOther || shown != before.shown, isInWorkspace(shown.path) {
                list.touch(shown.path)
            }
            let edited = isOther ? now.dirty : now.dirty.subtracting(before.dirty)
            for path in edited.map(\.path).sorted() where isInWorkspace(path) {
                list.markEdited(path)
            }
        }
    }

    private func isInWorkspace(_ filePath: String) -> Bool {
        WorkspacePaths.folder(for: filePath, in: workspace.folders) != nil
    }

    /// Takes a file off the list; the file itself stays.
    public func remove(_ filePath: String) {
        change { $0.remove(filePath) }
    }

    /// Without a difference nothing is written.
    private func change(_ edit: (inout RecentFileList) -> Void) {
        var next = list
        edit(&next)
        guard next != list, let workspaceId = last.workspaceId else {
            return
        }
        list = next
        settings.update { $0.recentFiles.save(next, for: workspaceId) }
    }
}
