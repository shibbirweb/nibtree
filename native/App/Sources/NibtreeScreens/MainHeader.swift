import NibtreeKit
import NibtreeUI
import SwiftUI

/// The bar at the top of the window (`src/lib/views/Header.svelte`): the folder, the active repository and its branch.
/// Their menus, and the buttons at the other end, come with later parts.
struct MainHeader: View {
    let store: WorkspaceStore
    let controlsInBar: Bool
    let openFolder: () -> Void

    var body: some View {
        NAppHeader(
            windowControls: controlsInBar,
            start: {
                if let folder = store.folders.first {
                    NButton(variant: .ghost, icon: .folder, action: openFolder) {
                        NText(folder.name, weight: .semibold, truncate: true)
                    }
                    .help(folder.root)
                    if let repository = store.activeRepository {
                        if showsRepository(in: folder) {
                            NText("/", tone: .faint)
                            NIcon(.folderGit, size: .medium)
                            NText(repository.name, truncate: true)
                                .help("Active repository: \(repository.root)")
                        }
                        branch
                    } else {
                        NText("No git repository", tone: .dim, size: .small)
                    }
                }
            })
    }

    /// Its name only helps when the folder is not simply one repository.
    private func showsRepository(in folder: WorkspaceFolder) -> Bool {
        store.repositories.count > 1 || store.repositories.first?.root != folder.root
    }

    @ViewBuilder
    private var branch: some View {
        let head = store.activeStatus?.head
        let name = ChangeWords.headerBranch(head)
        NIcon(.branch, size: .medium)
        NText(name, truncate: true).help("Branch: \(name)")
        if let head, head.ahead > 0 {
            syncCount(head.ahead, isUp: true, title: "Commits to push")
        }
        if let head, head.behind > 0 {
            syncCount(head.behind, isUp: false, title: "Commits to pull")
        }
    }

    private func syncCount(_ count: Int, isUp: Bool, title: String) -> some View {
        NStack(direction: .row, gap: .none, align: .center) {
            NText("\(count)", tone: .dim, size: .small)
            NIcon(isUp ? .arrowUp : .arrowDown, size: .small, tone: .dim)
        }
        .fixedSize()
        .help(title)
    }
}
