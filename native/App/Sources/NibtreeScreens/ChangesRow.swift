import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// One row of the Changes list (`RepoSection.svelte`, `CleanRepoList.svelte` and `FileRow.svelte`).
struct ChangesRow: View {
    let row: ChangeRow
    /// Several repositories are shown: groups and files are indented under theirs.
    let isNested: Bool
    let isSelected: Bool
    let activeRoot: String?
    /// Something runs in the workspace: the buttons are off.
    let isBusy: Bool
    let changes: ChangesStore
    let select: (FileSelection) -> Void
    /// Opens a menu at a point of the window.
    let openMenu: ([NMenuItem], CGPoint) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch row {
        case .repository(let repo, let changeCount, let operation, let isOpen):
            ChangesRepositoryRow(
                repo: repo, changeCount: changeCount, operation: operation, isOpen: isOpen, isLoading: false,
                isActive: repo.root == activeRoot, changes: changes, toggle: { changes.toggle(row) },
                openMenu: openMenu)
        case .group(let group, let repoRoot, let count, let isOpen):
            NCollapsible(title: group.title, open: folding(isOpen), count: count, nested: isNested) { isHovered in
                headingButtons(group, repoRoot: repoRoot, isHovered: isHovered)
            } content: {
                EmptyView()
            }
        case .file(let file, let group, let repoRoot):
            fileRow(file, group: group, repoRoot: repoRoot)
        case .nothing(let title):
            NEmptyState(
                title: title, icon: .check, iconStyle: .circle, iconTone: .success, titleTone: .dim)
        case .cleanRepositories(let count, let isOpen):
            NCollapsible(title: "No Changes", open: folding(isOpen), count: count, dim: true) {
                EmptyView()
            }
        case .cleanRepository(let repo, let isLoading, let operation):
            ChangesRepositoryRow(
                repo: repo, changeCount: nil, operation: operation, isOpen: nil, isLoading: isLoading,
                isActive: repo.root == activeRoot, changes: changes, toggle: nil, openMenu: openMenu)
        }
    }

    private func folding(_ isOpen: Bool) -> Binding<Bool> {
        Binding(get: { isOpen }, set: { _ in changes.toggle(row) })
    }

    // MARK: Headings

    @ViewBuilder
    private func headingButtons(_ group: ChangeGroup, repoRoot: String, isHovered: Bool) -> some View {
        if group == .conflicts {
            // The list of conflicts comes with part 39.
            NButton("Resolve...", size: .mini, disabled: true, action: {})
        } else if isHovered {
            NStack(direction: .row, gap: .none) {
                if group == .staged {
                    headingButton(.minus, "Unstage all") { await changes.unstageAll(in: repoRoot) }
                } else {
                    headingButton(.discard, "Discard all", tone: .dimDanger) { await changes.discardAll(in: repoRoot) }
                    headingButton(.plus, "Stage all") { await changes.stageAll(in: repoRoot) }
                }
            }
        }
    }

    private func headingButton(
        _ icon: GMIconName, _ label: String, tone: NIconButtonTone = .default,
        _ work: @escaping @MainActor () async -> Void
    ) -> some View {
        NIconButton(icon: icon, label: label, iconSize: .medium, size: .row, tone: tone, disabled: isBusy) {
            Task { await work() }
        }
    }

    // MARK: Files

    private func fileRow(_ file: FileStatus, group: ChangeGroup, repoRoot: String) -> some View {
        let kind: ChangeKind? =
            switch group {
            case .conflicts: nil
            case .staged: file.staged
            case .unstaged: file.unstaged
            }
        let note = group == .unstaged ? ChangeWords.submodule(file.submodule) : ""
        let (name, directory) = FilePath.split(file.path)
        return NFileRow(
            kind: letter(kind), name: name, directory: directory, note: note,
            badge: file.submodule == nil ? "" : "submodule", icon: FileIcons.view(for: name, in: colorScheme),
            selected: isSelected, nested: isNested,
            title: ChangeWords.rowTitle(file, kind: kind, note: note),
            actions: buttons(file, group: group, repoRoot: repoRoot),
            onSelect: {
                // A conflict opens the merge tool, which comes later.
                if let area = group.area {
                    select(FileSelection(repoRoot: repoRoot, path: file.path, area: area))
                }
            },
            onActivate: { Task { await changes.activate(file, in: group, repoRoot: repoRoot) } }
        )
        .hearsPointer { spot in
            openMenu(ChangesPanelMenu(changes: changes).items(for: file, in: group, repoRoot: repoRoot), spot)
        }
    }

    private func buttons(_ file: FileStatus, group: ChangeGroup, repoRoot: String) -> [NFileRowAction] {
        let changes = changes
        switch group {
        case .conflicts:
            // The merge tool comes with part 40.
            return [NFileRowAction(icon: .merge, title: "Resolve in merge tool", disabled: true) {}]
        case .staged:
            return [
                NFileRowAction(icon: .minus, title: "Unstage", disabled: isBusy) {
                    Task { await changes.unstage([file], in: repoRoot) }
                }
            ]
        case .unstaged:
            let stage = NFileRowAction(icon: .plus, title: "Stage", disabled: isBusy) {
                Task { await changes.stage([file], in: repoRoot) }
            }
            // A submodule goes back to its commit by Update, in its menu.
            guard file.submodule == nil else {
                return [stage]
            }
            let discard = NFileRowAction(icon: .discard, title: "Discard changes", danger: true, disabled: isBusy) {
                Task { await changes.discard([file], in: repoRoot) }
            }
            return [discard, stage]
        }
    }

    /// Nil is a conflict's mark.
    private func letter(_ kind: ChangeKind?) -> NStatusLetter.Kind? {
        switch kind {
        case nil: nil
        case .added: .added
        case .modified, .unknown: .modified
        case .deleted: .deleted
        case .renamed: .renamed
        case .typechange: .typechange
        case .untracked: .untracked
        }
    }
}
