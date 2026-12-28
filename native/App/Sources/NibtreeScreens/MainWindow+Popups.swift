import AppKit
import NibtreeKit

/// What lies over the window, and what its menus and popups are worked out from.
extension MainWindow {
    /// What the popups need of the window: none opens over a dialog.
    func connectPopups() {
        popups.isCovered = { [weak self] in self.map { $0.isCovered || $0.bar.isOpen } ?? true }
        popups.menuInputs = { [weak self] in self?.menuInputs ?? MenuInputs() }
        popups.has = { [weak self] in self?.commands.has($0) ?? false }
    }

    /// Tells whoever wants the keyboard later how it is by then.
    func connectKeyboard() {
        texts.keyboard.isCovered = { [weak self] in
            guard let self else {
                return true
            }
            return isDialogOpen || chrome.contextMenu != nil || openMenu != nil
        }
        texts.keyboard.holder = { [weak self] in
            guard let self, let holder = firstResponder, holder !== self else {
                return nil
            }
            // A text field types through an editor that all fields of the window share.
            if let editor = holder as? NSTextView, editor.isFieldEditor {
                return (editor.delegate as AnyObject?) ?? editor
            }
            return holder
        }
    }

    /// A dialog, a menu or the like lies over the window.
    var isCovered: Bool {
        attachedSheet != nil || chrome.isShortcutsOpen || dialogs.active != nil
    }

    /// Something in front of the window asks for an answer, or searches.
    var isDialogOpen: Bool {
        isCovered || popups.current != nil || bar.isOpen
    }

    /// What the menu bar's state is worked out from.
    var menuInputs: MenuInputs {
        var inputs = MenuInputs(settings.preferences)
        inputs.folderCount = store.folders.count
        inputs.repository = store.menuRepository
        inputs.repositoryFile = store.menuFile(at: tabs.shownFile)
        inputs.read(settings.state)
        inputs.read(tabs)
        inputs.read(texts)
        return inputs
    }
}
