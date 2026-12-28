import CoreGraphics
import NibtreeKit
import NibtreeUI

extension MainWindow {
    /// Opens a file in the editor, with `pin` in a tab that stays. The one door for it.
    public func openFile(_ path: String, pin: Bool = false) {
        tabs.openFile(path, pin: pin)
    }

    /// Gives the tabs and the Files panel what they need of the window.
    func connectFiles() {
        tabs.dialogs = dialogs
        tabs.copyText = { SystemActions.copy($0) }
        tabs.settingsRead = { [weak self] in
            if let reading = self?.readSettings() {
                await reading.value
            }
        }
        tabs.serve(files)
        texts.connect(dialogs: dialogs) { [weak self] folder, name in
            await self?.askWhere(folder: folder, name: name)
        }
        texts.focusStrip = { [weak self] groupId in
            // The text that had it lets go in any case.
            _ = self?.makeFirstResponder(nil)
            self?.chrome.stripTurns[groupId, default: 0] += 1
        }
        files.host.dialogs = dialogs
        files.host.asksBeforeMoving = { [weak settings] in
            settings?.preferences[Preferences.confirmDragAndDrop] ?? true
        }
        files.host.copyText = { SystemActions.copy($0) }
    }

    /// Gives the Changes list its workspace and what else it needs of the window.
    func connectChanges() {
        changes.host.dialogs = dialogs
        changes.host.copyText = { SystemActions.copy($0) }
        changes.host.openFile = { [texts] in texts.open($0) }
        changes.host.showPanel = { [weak settings] in settings?.update { $0.showPanel(.changes) } }
        changes.serve(navigation)
        changes.connect(to: store)
    }

    /// What a picture still waits for, in words, or nil.
    public var unfinished: String? {
        store.unfinished ?? tabs.unfinished ?? texts.unfinished ?? files.unfinished ?? popups.unfinished
            ?? bar.unfinished ?? FileIcons.store.unfinished
    }

    // MARK: Scenes

    /// Does a scene's `openFileMenu`: the menu of the row whose path ends like this, at a point of the window.
    public func openFileMenu(_ relativePath: String, at point: CGPoint) throws {
        let menu = FilesPanelMenu(
            files: files, changes: changes, settings: settings, messages: messages, addFolder: {})
        chrome.openContextMenu(menu.items(of: try files.entry(endingIn: relativePath)), at: point)
    }

    /// Does a scene's `openChangeMenu`. Its `repoRoot` is the repository's path in the open folder.
    public func openChangeMenu(_ wanted: FileSelection, at point: CGPoint) throws {
        let file = try changes.file(wanted, in: store)
        let items = ChangesPanelMenu(changes: changes)
            .items(for: file.status, in: wanted.area == .staged ? .staged : .unstaged, repoRoot: file.repoRoot)
        chrome.openContextMenu(items, at: point)
    }

    /// Does a scene's `chooseItem`: an item of the open menu, by its words.
    public func chooseItem(_ label: String) throws {
        for case .command(let command) in chrome.contextMenu?.items ?? [] where command.label == label {
            chrome.contextMenu = nil
            command.action()
            return
        }
        throw SceneProblem("No item \"\(label)\" in an open menu")
    }

    /// The words of the menu that a right click opened.
    var menuWords: [String] {
        (chrome.contextMenu?.items ?? []).compactMap { item in
            switch item {
            case .command(let command): command.label
            case .submenu(let submenu): submenu.label
            case .separator: nil
            }
        }
    }
}
