import NibtreeKit
import NibtreeUI
import SwiftUI

/// The bar at the bottom of the window (`src/lib/views/StatusBar.svelte`): the active repository's state, and how many
/// statuses are read while a folder opens.
struct MainStatusBar: View {
    let store: WorkspaceStore
    var look = NStatusBarLook.flat

    var body: some View {
        NStatusBar(
            look: look,
            start: {
                if let repository = store.activeRepository {
                    NStatusItem(text: repository.name, icon: .folderGit)
                        .help("Repository \(repository.root)")
                    if let status = store.activeStatus {
                        state(status, of: repository)
                    }
                } else if let folder = store.folders.first {
                    NStatusItem(text: folder.name, icon: .folder)
                }
            },
            end: {
                if let loading = store.loadingChanges {
                    NStatusItem(
                        text: OpeningProgress.loadingChanges(done: loading.done, total: loading.total),
                        leading: { NSpinner(label: "Reading changes", size: .small) }, trailing: { EmptyView() }
                    )
                    .help("Reading the changes of each repository; you can already work")
                }
            })
    }

    @ViewBuilder
    private func state(_ status: RepoStatus, of repository: RepoInfo) -> some View {
        let conflicts = status.files.filter(\.conflicted).count
        if let branch = ChangeWords.statusBranch(status.head) {
            NStatusItem(text: branch, icon: .branch, limit: .branch)
                .help("Branch \(branch) of \(repository.name)")
        }
        if !status.files.isEmpty {
            NStatusItem(text: ChangeWords.count(status.files.count, "change", "changes"), icon: .gitCompare)
                .help("Changed files in \(repository.name)")
        }
        if conflicts > 0 {
            NStatusItem(text: ChangeWords.count(conflicts, "conflict", "conflicts"), icon: .alert, tone: .danger)
        }
        if status.op.kind != .none {
            NStatusItem(text: status.op.description, limit: .operation)
        }
    }
}
