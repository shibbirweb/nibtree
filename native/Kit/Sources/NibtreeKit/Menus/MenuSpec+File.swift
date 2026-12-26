extension MenuSpec {
    /// The menu with the app's name.
    static func app(_ mode: MenuMode, _ appName: String) -> TopMenu {
        let updates: [MenuEntry] = mode == .app ? [.item(.appCheckForUpdates, "Check for Updates...")] : []
        let others: [MenuEntry] = [
            .line,
            .item(.appSettings, "Settings...", "CmdOrCtrl+,"),
            .line,
            .system(.services),
            .line,
            .system(.hide, "Hide \(appName)"),
            .system(.hideOthers, "Hide Others"),
            .system(.showAll, "Show All"),
            .line,
            .system(.quit, "Quit \(appName)"),
        ]
        return TopMenu(appName, role: .app, [.item(.appAbout, "About \(appName)")] + updates + others)
    }

    static var file: TopMenu {
        TopMenu(
            "File",
            [
                .item(.fileNewFile, "New File", "CmdOrCtrl+N"),
                .item(.fileNewWindow, "New Window", "CmdOrCtrl+Shift+N"),
                .line,
                .item(.fileOpenFolder, "Open Folder..."),
                .item(.fileOpenFolderNewWindow, "Open Folder in New Window..."),
                .item(.fileOpenWorkspace, "Open Workspace from File..."),
                .recent("Open Recent", clear: MenuItemSpec(.fileClearRecent, "Clear Recent")),
                .line,
                .item(.fileAddFolder, "Add Folder to Workspace..."),
                .item(.fileSaveWorkspace, "Save Workspace As..."),
                .line,
                .item(.fileSave, "Save", "CmdOrCtrl+S"),
                .item(.fileSaveAll, "Save All", "CmdOrCtrl+Alt+S"),
                .item(.fileRevert, "Revert File"),
                .item(.fileCompareWithClipboard, "Compare with Clipboard"),
                .item(.fileCompareWith, "Compare with..."),
                .item(.fileLocalHistory, "Show Local History"),
                .item(.fileRecentlyDeleted, "Recently Deleted Files..."),
                .line,
                .item(.fileCloseTab, "Close Tab", "CmdOrCtrl+W"),
                .item(.fileReopenClosedTab, "Reopen Closed Tab", "CmdOrCtrl+Shift+T"),
                .item(.fileCloseFolder, "Close Folder"),
                .item(.fileCloseWindow, "Close Window", "CmdOrCtrl+Shift+W"),
            ])
    }

    /// The keys of Find to Select All Occurrences are the editor's own (`editorShortcuts.ts`), as in the Code menu.
    static func edit(_ mode: MenuMode) -> TopMenu {
        let typing: [MenuEntry] = [
            .item(.editUndo, "Undo", "CmdOrCtrl+Z"),
            .item(.editRedo, "Redo", "Shift+CmdOrCtrl+Z"),
            .line,
            .system(.cut),
            .system(.copy),
            .system(.paste),
            .item(.editDelete, "Delete"),
            .item(.editSelectAll, "Select All", "CmdOrCtrl+A"),
            .line,
            .item(.editFind, "Find...", "CmdOrCtrl+F"),
            .item(.editReplace, "Replace...", "CmdOrCtrl+R"),
            .item(.editFindNext, "Find Next", "CmdOrCtrl+G"),
            .item(.editFindPrevious, "Find Previous", "Shift+CmdOrCtrl+G"),
            .item(.editSelectAllOccurrences, "Select All Occurrences", "Ctrl+Cmd+G"),
        ]
        let searching: [MenuEntry] = [
            .line,
            .item(.editFindInFiles, "Find in Files...", "CmdOrCtrl+Shift+F"),
            .item(.editReplaceInFiles, "Replace in Files...", "CmdOrCtrl+Shift+R"),
            .line,
            .item(.editGoToFile, "Go to File...", "CmdOrCtrl+P"),
            .item(.editRecentFiles, "Recent Files...", "CmdOrCtrl+E"),
            .item(.editNavigationBar, "Jump to Navigation Bar", "Cmd+Up"),
            .item(.editGoToClass, "Go to Class...", "CmdOrCtrl+O"),
            .item(.editGoToSymbol, "Go to Symbol...", "CmdOrCtrl+Alt+O"),
            // Two presses of Shift cannot be a menu's key, so the words say it.
            .item(.editSearchEverywhere, "Search Everywhere (Double Shift)"),
        ]
        return TopMenu("Edit", mode == .app ? typing + searching : typing)
    }
}
