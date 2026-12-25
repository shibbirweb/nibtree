import NibtreeKit
import NibtreeUI
import SwiftUI

/// The bar at the top of the window (`src/lib/views/Header.svelte`): the workspace and the active repository with their
/// menus, and its branch. The branch's menu, and the buttons at both ends, come with later parts.
struct MainHeader: View {
    let store: WorkspaceStore
    let settings: SettingsStore
    let chrome: WindowChrome
    let perform: @MainActor (HeaderMenuItem.Action) -> Void

    var body: some View {
        NAppHeader(
            busy: store.busy.map { "\($0)..." } ?? "", windowControls: chrome.controlsInBar,
            start: {
                if let workspace = store.workspace {
                    NMenuButton(
                        items: items(.workspace), label: "Workspace \(workspace.name)", icon: .folder,
                        isOpen: isOpen(.workspace)
                    ) {
                        NText(workspace.name, weight: .semibold, truncate: true)
                    }
                    .help(workspace.folders.map(\.root).joined(separator: "\n"))
                    if HeaderMenus.showsRepositories(workspace, store.repositories) {
                        NText("/", tone: .faint)
                        repositoryPicker
                    }
                    if store.activeRepository != nil {
                        branch
                    } else {
                        NText("No git repository", tone: .dim, size: .small)
                    }
                }
            })
    }

    private var repositoryPicker: some View {
        let name = store.activeRepository?.name ?? "Select repository"
        return NMenuButton(
            items: items(.repository), label: "Active repository \(name)", icon: .folderGit,
            count: store.repositories.count, isOpen: isOpen(.repository)
        ) {
            NText(name, truncate: true)
        }
        .help("Active repository: \(store.activeRepository?.root ?? "none")")
    }

    private func isOpen(_ menu: HeaderMenu) -> Binding<Bool> {
        Binding {
            chrome.openMenu == menu
        } set: { isOpen in
            if isOpen {
                chrome.openMenu = menu
            } else if chrome.openMenu == menu {
                chrome.openMenu = nil
            }
        }
    }

    private func items(_ menu: HeaderMenu) -> [NMenuItem] {
        let recent = menu == .workspace ? RecentEntry.all(settings.state, besides: store.workspace) : []
        return store.lines(of: menu, recent: recent).map { line -> NMenuItem in
            switch line {
            case .separator:
                return .separator
            case .item(let item):
                return command(item)
            case .submenu(let label, let items):
                return .submenu(NMenuSubmenu(label: label, submenu: items.map { command($0) }))
            }
        }
    }

    private func command(_ item: HeaderMenuItem) -> NMenuItem {
        .command(
            NMenuCommand(label: item.label, hint: item.hint, checked: item.isChecked) { [perform] in
                perform(item.action)
            })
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
