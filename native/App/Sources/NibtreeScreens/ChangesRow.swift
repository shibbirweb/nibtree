import NibtreeKit
import NibtreeUI
import SwiftUI

/// One row of the Changes list (`RepoSection.svelte`, `CleanRepoList.svelte` and `FileRow.svelte`).
struct ChangesRow: View {
    let row: ChangeRow
    /// Several repositories are shown: groups and files are indented under theirs.
    let isNested: Bool
    let isSelected: Bool
    let activeRoot: String?
    /// Folds or opens the row.
    let toggle: () -> Void
    let select: (FileSelection) -> Void
    /// Makes the repository with this root the active one.
    let activate: (String) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch row {
        case .repository(let repo, let changeCount, let operation, let isOpen):
            heading(repo, changeCount: changeCount, operation: operation, isOpen: isOpen)
        case .group(let group, _, let count, let isOpen):
            NCollapsible(title: group.title, open: folding(isOpen), count: count, nested: isNested) {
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
            cleanRow(repo, isLoading: isLoading, operation: operation)
        }
    }

    private func heading(
        _ repo: RepoInfo, changeCount: Int, operation: OpState?, isOpen: Bool
    ) -> some View {
        NRow(size: .section, expanded: isOpen ? .open : .closed, mark: repo.root == activeRoot, action: toggle) {
            NText(repo.name, weight: .semibold, truncate: true)
            NBadge(
                count: changeCount, tone: .quiet, size: .large,
                label: ChangeWords.count(changeCount, "changed file", "changed files"))
            if let operation {
                pill(operation)
            }
            NSpacer()
        } actions: {
            activeButton(repo)
        }
        .help(title(of: repo))
    }

    private func folding(_ isOpen: Bool) -> Binding<Bool> {
        Binding(get: { isOpen }, set: { _ in toggle() })
    }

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
            onSelect: {
                // A conflict opens the merge tool, which comes later.
                if let area = group.area {
                    select(FileSelection(repoRoot: repoRoot, path: file.path, area: area))
                }
            })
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

    private func cleanRow(_ repo: RepoInfo, isLoading: Bool, operation: OpState?) -> some View {
        NRow(size: .group, mark: repo.root == activeRoot) {
            NIcon(.folderGit, size: .medium, tone: .faint)
            NText(repo.name, truncate: true)
            if let operation {
                pill(operation)
            }
            NSpacer()
            if isLoading {
                NText("reading status", tone: .faint, size: .small)
            }
        } actions: {
            activeButton(repo)
        }
        .help(title(of: repo))
    }

    private func pill(_ operation: OpState) -> some View {
        NPill(ChangeWords.operation(operation.kind) ?? "", tone: .warning, strong: true).help(operation.description)
    }

    private func activeButton(_ repo: RepoInfo) -> some View {
        let isActive = repo.root == activeRoot
        return NIconButton(
            icon: .folderGit, label: "Set \(repo.name) as active repository", iconSize: .medium, size: .row,
            title: isActive ? "Active repository" : "Set as active repository", disabled: isActive,
            action: { activate(repo.root) })
    }

    private func title(of repo: RepoInfo) -> String {
        repo.root == activeRoot ? "\(repo.root), active repository" : repo.root
    }
}
