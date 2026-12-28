import NibtreeKit
import NibtreeUI
import SwiftUI

/// A repository in the Changes list: the heading over its files, or a line under No Changes. Of its buttons only
/// Refresh is here; the branch, Sync, Commit and "..." come with parts 38, 30 and 29.
struct ChangesRepositoryRow: View {
    let repo: RepoInfo
    /// Nil for one without changes, which is a line without a fold.
    let changeCount: Int?
    let operation: OpState?
    let isOpen: Bool?
    let isLoading: Bool
    let isActive: Bool
    let changes: ChangesStore
    let toggle: (() -> Void)?
    let openMenu: ([NMenuItem], CGPoint) -> Void

    var body: some View {
        NRow(
            size: changeCount == nil ? .group : .section, expanded: isOpen.map { $0 ? .open : .closed }, mark: isActive,
            action: toggle
        ) {
            words
        } actions: {
            if changeCount == nil, !isActive {
                NIconButton(
                    icon: .folderGit, label: "Set \(repo.name) as active repository", iconSize: .medium, size: .row,
                    title: "Set as active repository",
                    action: { Task { await changes.perform(.activateRepository, onRepository: repo.root) } })
            }
        }
        .hearsPointer(
            onContextMenu: { spot in
                openMenu(ChangesPanelMenu(changes: changes).items(forRepository: repo.root), spot)
            }
        )
        .help(changes.title(ofRepository: repo))
    }

    @ViewBuilder
    private var words: some View {
        if changeCount == nil {
            NIcon(.folderGit, size: .medium, tone: .faint)
        }
        NText(repo.name, weight: changeCount == nil ? nil : .semibold, truncate: true)
        if repo.submodule {
            NTag("submodule", variant: .outline, size: .small).help("A submodule of the repository around it")
        } else if repo.worktree {
            NTag("worktree", variant: .outline, size: .small).help("A linked worktree")
        }
        if ChangeSections.showsRelativePath(repo) {
            NText(repo.relativePath, tone: .faint, size: .small, truncate: true).givesWay()
        }
        if let changeCount {
            NBadge(
                count: changeCount, tone: .quiet, size: .large,
                label: ChangeWords.count(changeCount, "changed file", "changed files"))
        }
        if let operation {
            NPill(ChangeWords.operation(operation.kind) ?? "", tone: .warning, strong: true)
                .help(operation.description)
        }
        NSpacer()
        if isLoading {
            NText("reading status", tone: .faint, size: .small)
        } else {
            RefreshRepositoryButton(repo: repo, changes: changes, size: .row)
        }
    }
}

/// Reads one repository again; its icon turns until that is done.
struct RefreshRepositoryButton: View {
    let repo: RepoInfo
    let changes: ChangesStore
    let size: NIconButtonSize

    var body: some View {
        NIconButton(
            icon: .refresh, label: "Refresh \(repo.name)", iconSize: .medium, size: size,
            spinning: changes.refreshing.contains(repo.root), title: "Refresh",
            action: { Task { await changes.refresh(repo.root) } })
    }
}
