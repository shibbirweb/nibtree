import NibtreeKit
import NibtreeUI

/// The menus of the Files panel, as the kit lists them, with what each item does.
@MainActor
struct FilesPanelMenu {
    let files: FilesStore
    let settings: SettingsStore
    let messages: WindowMessages
    let addFolder: @MainActor () -> Void

    /// Of a row, or of all that are selected when it is one of them.
    func items(of entry: TreeEntry) -> [NMenuItem] {
        let menu = files.openMenu(on: entry, splitEditor: settings.preferences[Preferences.splitEditor])
        return items(menu.lines, for: menu.targets)
    }

    /// Of the room below the rows; nothing with several workspace folders.
    func itemsBelowRows() -> [NMenuItem] {
        files.openMenuBelowRows().map { items($0.lines, for: $0.targets) } ?? []
    }

    private func items(_ lines: [FilesMenuLine], for targets: [TreeEntry]) -> [NMenuItem] {
        lines.map { line -> NMenuItem in
            switch line {
            case .separator:
                return .separator
            case .item(let item) where item.isSubmenu:
                return .submenu(NMenuSubmenu(label: item.label, submenu: [], disabled: item.isDisabled))
            case .item(let item):
                return .command(
                    NMenuCommand(label: item.label, disabled: item.isDisabled, hint: item.hint) {
                        Task { await run(item, for: targets) }
                    })
            }
        }
    }

    private func run(_ item: FilesMenuItem, for targets: [TreeEntry]) async {
        guard await !files.perform(item.action, on: targets) else {
            return
        }
        switch item.action {
        case .showInChanges: settings.update { $0.showPanel(.changes) }
        case .addFolder: addFolder()
        case .reveal:
            if let entry = targets.first, !SystemActions.reveal(entry.path) {
                messages.show(.error, "\(item.label) failed", detail: "\(entry.name) is not there anymore.")
            }
        default: break
        }
    }
}
