import NibtreeKit
import NibtreeUI

/// The menus of the Changes list, as the kit lists them, with what each item does.
@MainActor
struct ChangesPanelMenu {
    let changes: ChangesStore

    func items(for file: FileStatus, in group: ChangeGroup, repoRoot: String) -> [NMenuItem] {
        items(changes.menu(for: file, in: group, repoRoot: repoRoot)) { [changes] action in
            await changes.perform(action, on: file, in: repoRoot)
        }
    }

    func items(forRepository repoRoot: String) -> [NMenuItem] {
        items(changes.menu(forRepository: repoRoot)) { [changes] action in
            await changes.perform(action, onRepository: repoRoot)
        }
    }

    private func items(
        _ lines: [ChangesMenuLine], run: @escaping @MainActor @Sendable (ChangesMenuItem.Action) async -> Void
    ) -> [NMenuItem] {
        lines.map { line -> NMenuItem in
            switch line {
            case .separator:
                return .separator
            case .ignore(let menu):
                return ignoreItem(menu)
            case .item(let item):
                return .command(
                    NMenuCommand(label: item.label, disabled: item.isDisabled, danger: item.isDanger) {
                        Task { await run(item.action) }
                    })
            }
        }
    }

    /// Add to .gitignore, here and in the Files panel.
    func ignoreItem(_ menu: IgnoreMenu) -> NMenuItem {
        let choices = { (target: IgnoreTarget) -> [NMenuItem] in
            menu.choices.map { choice -> NMenuItem in
                .command(
                    NMenuCommand(label: choice.pattern, disabled: changes.isBusy, hint: choice.kind.hint) { [changes] in
                        Task { await changes.ignore(choice, in: target, of: menu.repoRoot) }
                    })
            }
        }
        let exclude = NMenuSubmenu(label: IgnoreMenu.excludeLabel, submenu: choices(.exclude))
        let edit = NMenuCommand(label: IgnoreMenu.editLabel) { [changes] in
            Task { await changes.editIgnoreFile(of: menu.repoRoot) }
        }
        let items: [NMenuItem] = [.separator, .submenu(exclude), .separator, .command(edit)]
        return .submenu(NMenuSubmenu(label: IgnoreMenu.label, submenu: choices(.gitignore) + items))
    }
}
