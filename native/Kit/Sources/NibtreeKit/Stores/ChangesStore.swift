import Observation

/// What a person did in a window's Changes list: the parts folded and the file selected (`layout.svelte.ts` and
/// `selection.svelte.ts` of `src/lib/views/changes`). It is the window's, so hiding the panel keeps it.
@MainActor
@Observable
public final class ChangesStore {
    public private(set) var layout = ChangesLayout()
    /// As it was picked. What is shown of it is in `ChangesList`, since the file may have moved or gone away.
    public private(set) var selection: FileSelection?
    /// Where the selected row was, to select the one next to it when it goes away.
    @ObservationIgnored private(set) var lastIndex = 0

    public init() {}

    /// The list for the repositories and statuses the workspace has now.
    public func list(of workspace: WorkspaceStore) -> ChangesList {
        list(ChangeSections.sections(workspace.repositories, statuses: workspace.statuses))
    }

    func list(_ sections: [RepoSection]) -> ChangesList {
        let isAlone = sections.count == 1
        let selectable = ChangeSelection.rows(sections) { [layout] repoRoot, group in
            !(isAlone || layout.isRepositoryOpen(repoRoot)) || !layout.isOpen(group, in: repoRoot)
        }
        return ChangesList(
            sections: sections, rows: ChangeRow.rows(sections, layout: layout), selectable: selectable,
            selected: selection.flatMap {
                ChangeSelection.resolve($0, sections: sections, rows: selectable, lastIndex: lastIndex)
            })
    }

    public func select(_ picked: FileSelection, in list: ChangesList) {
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
    /// The rows the arrow keys go to.
    public let selectable: [FileSelection]
    public let selected: FileSelection?

    /// The id of the selected row.
    public var selectedId: String? { selected.map { ChangeRow.id(of: $0) } }
    /// Files are indented under their repository.
    public var isNested: Bool { sections.count > 1 }
}
