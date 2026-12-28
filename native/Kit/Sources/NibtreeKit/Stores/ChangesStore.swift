import Observation

/// What a person did in a window's Changes list: the parts folded and the file selected (`layout.svelte.ts` and
/// `selection.svelte.ts` of `src/lib/views/changes`). It is the window's, so hiding the panel keeps it. What the
/// buttons, keys and menus do is in the files beside this one.
@MainActor
@Observable
public final class ChangesStore {
    public internal(set) var layout = ChangesLayout()
    /// As it was picked. What is shown of it is in `ChangesList`, since the file may have moved or gone away.
    public private(set) var selection: FileSelection?
    /// Where the selected row was, to select the one next to it when it goes away.
    @ObservationIgnored private(set) var lastIndex = 0
    /// The repository someone worked in last, which the commit box is for (part 29).
    public internal(set) var workedIn: String?
    /// The ones that Refresh reads right now.
    public internal(set) var refreshing: Set<String> = []
    /// Grows when the selected row should come into view.
    public internal(set) var reveals = 0
    @ObservationIgnored public var host = ChangesHost()
    /// Nil until `connect`.
    @ObservationIgnored private(set) var workspace: WorkspaceStore?
    @ObservationIgnored let memory = ChangeRowsMemory()

    public init() {}

    /// Gives it the workspace that its actions are for. From then on the selection follows the statuses.
    public func connect(to workspace: WorkspaceStore) {
        self.workspace = workspace
        followStatuses()
    }

    /// A file that was staged takes the selection along, and one that is gone gives it to the row beside it: for good,
    /// so that it does not jump back when the file changes again.
    private func followStatuses() {
        guard let workspace else {
            return
        }
        withObservationTracking {
            _ = (workspace.statuses, workspace.repositories)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followStatuses()
            }
        }
        settle(in: list(of: workspace))
    }

    func settle(in list: ChangesList) {
        guard let selection else {
            return
        }
        if list.selected != selection {
            self.selection = list.selected
        }
        if let index = list.selected.flatMap({ list.selectable.firstIndex(of: $0) }) {
            lastIndex = index
        }
    }

    /// The list for the repositories and statuses the workspace has now.
    public func list(of workspace: WorkspaceStore) -> ChangesList {
        list(memory.sections(of: workspace.repositories, statuses: workspace.statuses))
    }

    func list(_ sections: [RepoSection]) -> ChangesList {
        let isAlone = sections.count == 1
        let selectable = ChangeSelection.rows(sections) { [layout] repoRoot, group in
            !(isAlone || layout.isRepositoryOpen(repoRoot)) || !layout.isOpen(group, in: repoRoot)
        }
        let rows = ChangeRow.rows(sections, layout: layout, groups: { memory.groups($0, $1) })
        return ChangesList(
            sections: sections, rows: rows, rooms: ChangeRoom.rooms(rows), selectable: selectable,
            selected: selection.flatMap {
                ChangeSelection.resolve($0, sections: sections, rows: selectable, lastIndex: lastIndex)
            })
    }

    public func select(_ picked: FileSelection, in list: ChangesList) {
        workedIn = picked.repoRoot
        selection = picked
        lastIndex = list.selectable.firstIndex(of: picked) ?? 0
    }

    /// The arrow keys: `offset` rows on, stopping at both ends. False when there is nothing to select.
    public func moveSelection(by offset: Int, in list: ChangesList) -> Bool {
        guard let next = ChangeSelection.moved(list.selected, by: offset, in: list.selectable) else {
            return false
        }
        select(next, in: list)
        return true
    }

    /// Folds or opens what is under a heading; other rows do not fold.
    public func toggle(_ row: ChangeRow) {
        switch row {
        case .repository(let repo, _, _, _): layout.toggleRepository(repo.root)
        case .group(let group, let repoRoot, _, _): layout.toggle(group, in: repoRoot)
        case .cleanRepositories(let count, _): layout.toggleClean(count: count)
        case .file, .nothing, .cleanRepository: break
        }
    }
}

/// The Changes list as it is shown.
public struct ChangesList: Equatable, Sendable {
    public let sections: [RepoSection]
    public let rows: [ChangeRow]
    /// The room above rows, by their ids.
    public let rooms: [String: ChangeRoom]
    /// The rows the arrow keys go to.
    public let selectable: [FileSelection]
    public let selected: FileSelection?

    /// The id of the selected row.
    public var selectedId: String? { selected.map { ChangeRow.id(of: $0) } }
    /// Files are indented under their repository.
    public var isNested: Bool { sections.count > 1 }
}
