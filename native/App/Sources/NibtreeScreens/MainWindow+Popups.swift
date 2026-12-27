import NibtreeKit

/// What lies over the window, and what its menus and popups are worked out from.
extension MainWindow {
    /// What the popups need of the window: none opens over a dialog.
    func connectPopups() {
        popups.isCovered = { [weak self] in self?.isCovered ?? true }
        popups.menuInputs = { [weak self] in self?.menuInputs ?? MenuInputs() }
        popups.has = { [weak self] in self?.commands.has($0) ?? false }
    }

    /// A dialog, a menu or the like lies over the window.
    var isCovered: Bool {
        attachedSheet != nil || chrome.isShortcutsOpen || dialogs.active != nil
    }

    /// Something in front of the window asks for an answer, or searches.
    var isDialogOpen: Bool {
        isCovered || popups.current != nil
    }

    /// What the menu bar's state is worked out from.
    var menuInputs: MenuInputs {
        var inputs = MenuInputs(settings.preferences)
        inputs.folderCount = store.folders.count
        inputs.repository = store.menuRepository
        inputs.read(settings.state)
        inputs.read(tabs)
        inputs.read(texts)
        return inputs
    }
}
