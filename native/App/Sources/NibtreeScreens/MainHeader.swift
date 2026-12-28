import NibtreeKit
import NibtreeUI
import SwiftUI

/// The bar at the top of the window (`src/lib/views/Header.svelte`): Back and Forward, the workspace and the active
/// repository with their menus, its branch, and the buttons for the bars, the theme and the settings. What a button
/// that is off does comes with its part: the branch's menu 30, the settings 52.
struct MainHeader: View {
    let store: WorkspaceStore
    let settings: SettingsStore
    let navigation: NavigationStore
    let chrome: WindowChrome
    var tint = NProjectTint.none
    let perform: @MainActor (HeaderMenuItem.Action) -> Void
    /// The window's own, so also what "System" is now.
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NAppHeader(
            busy: store.busy.map { "\($0)..." } ?? "",
            look: settings.preferences[Preferences.roundedPanels] ? .rounded : .flat, tint: tint,
            windowControls: chrome.controlsInBar,
            start: {
                if let workspace = store.workspace {
                    history
                    NDivider(direction: .vertical)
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
            },
            end: {
                if store.workspace != nil {
                    barButton(.left)
                    barButton(.right)
                    NDivider(direction: .vertical)
                    NIconButton(icon: .sun, label: "Toggle light/dark theme", iconSize: .regular) {
                        settings.set(Preferences.theme, to: colorScheme == .dark ? .light : .dark)
                    }
                    NIconButton(
                        icon: .settings, label: "Settings", iconSize: .regular, title: title("Settings", .appSettings),
                        disabled: true, action: {})
                }
            })
    }

    private var history: some View {
        NStack(direction: .row, gap: .xxs) {
            NIconButton(
                icon: .arrowLeft, label: "Go back", iconSize: .regular, size: .header,
                title: title("Go Back", .navGoBack), disabled: !navigation.canGoBack
            ) {
                navigation.start(.navGoBack)
            }
            NIconButton(
                icon: .arrowRight, label: "Go forward", iconSize: .regular, size: .header,
                title: title("Go Forward", .navGoForward), disabled: !navigation.canGoForward
            ) {
                navigation.start(.navGoForward)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation history")
    }

    private func title(_ words: String, _ command: CommandId) -> String {
        command.words(after: words, settings.customKeys)
    }

    /// Hides or shows an activity bar.
    private func barButton(_ side: WindowSide) -> some View {
        let isLeft = side == .left
        let isShown = isLeft ? settings.state.isLeftBarVisible : settings.state.isRightBarVisible
        return NButton(
            variant: .ghost, layout: isLeft ? .sidebarLeft : .sidebarRight, layoutActive: isShown
        ) {
            settings.update { $0.toggleActivityBar(side) }
        }
        .help("\(isShown ? "Hide" : "Show") \(isLeft ? "Left" : "Right") Activity Bar")
        .accessibilityLabel("Toggle \(side.rawValue) activity bar")
        .accessibilityAddTraits(isShown ? .isSelected : [])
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

    private var branch: some View {
        let head = store.activeStatus?.head
        let name = ChangeWords.headerBranch(head)
        return NButton(variant: .ghost, icon: .branch, trailingIcon: .chevronDown, action: {}) {
            NText(name, truncate: true)
            if let head, head.ahead > 0 {
                syncCount(head.ahead, isUp: true, title: "Commits to push")
            }
            if let head, head.behind > 0 {
                syncCount(head.behind, isUp: false, title: "Commits to pull")
            }
        }
        .help("Branch: \(name)")
        .accessibilityLabel("Branch \(name)")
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
