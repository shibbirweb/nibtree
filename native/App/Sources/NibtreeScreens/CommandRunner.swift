import AppKit
import NibtreeKit

/// What the commands do in one window (`HANDLERS` in `src/lib/menu/menuActions.ts`). A command that is not in here is
/// grey in the menu bar; `CommandId.waiting` says which part of the plan brings it.
@MainActor
public final class CommandRunner {
    private var actions: [CommandId: @MainActor () -> Void] = [:]

    init(window: MainWindow) {
        actions = Self.typing
        for (command, link) in HelpLink.commands {
            actions[command] = { [weak window] in window?.open(link) }
        }
        addFolders(window)
        addLooks(window.settings)
        addPanels(window.settings)
        addTabs(window.tabs)
        addGroups(window.tabs)
        addTexts(window)
        actions[.helpShortcuts] = { [weak window] in window?.isShortcutsOpen = true }
    }

    private func addFolders(_ window: MainWindow) {
        actions[.fileNewWindow] = { [weak window] in window?.openNewWindow() }
        actions[.fileOpenFolder] = { [weak window] in window?.chooseFolder() }
        actions[.fileOpenFolderNewWindow] = { [weak window] in window?.openFolderInNewWindow() }
        actions[.fileOpenWorkspace] = { [weak window] in window?.chooseWorkspaceFile() }
        actions[.fileClearRecent] = { [weak window] in window?.settings.update { $0.clearRecent() } }
        actions[.fileAddFolder] = { [weak window] in window?.chooseFolderToAdd() }
        actions[.fileSaveWorkspace] = { [weak window] in window?.saveWorkspaceAs() }
        actions[.fileCloseFolder] = { [weak window] in window?.closeFolder() }
        actions[.fileCloseWindow] = { [weak window] in window?.performClose(nil) }
    }

    private func addLooks(_ settings: SettingsStore) {
        let themes: [(CommandId, ThemeSetting)] = [
            (.viewThemeLight, .light), (.viewThemeDark, .dark), (.viewThemeSystem, .system),
        ]
        for (command, theme) in themes {
            actions[command] = { [weak settings] in settings?.set(Preferences.theme, to: theme) }
        }
        let icons: [(CommandId, FileIconMode)] = [
            (.viewFileIconsOff, .off), (.viewFileIconsMinimal, .minimal), (.viewFileIconsMaterial, .material),
        ]
        for (command, mode) in icons {
            actions[command] = { [weak settings] in settings?.set(Preferences.fileIcons, to: mode) }
        }
        let steps: [(CommandId, Double)] = [(.viewZoomIn, 1), (.viewZoomOut, -1)]
        for (command, step) in steps {
            actions[command] = { [weak settings] in
                guard let settings else {
                    return
                }
                // To a half, as in the current app; the setting stays between its smallest and largest size.
                let size = settings.preferences[Preferences.editorFontSize]
                settings.set(Preferences.editorFontSize, to: ((size + step) * 2).rounded() / 2)
            }
        }
        actions[.viewZoomReset] = { [weak settings] in
            settings?.set(Preferences.editorFontSize, to: Preferences.editorFontSize.fallback)
        }
    }

    private func addPanels(_ settings: SettingsStore) {
        let changes: [(CommandId, @Sendable (inout WindowState) -> Void)] = [
            (.viewChanges, { $0.showPanel(.changes) }),
            (.viewSidebar, { $0.toggleLeftSide() }),
            (.viewFilesPanel, { $0.togglePanel(.files) }),
            (.viewLeftActivityBar, { $0.toggleActivityBar(.left) }),
            (.viewRightActivityBar, { $0.toggleActivityBar(.right) }),
            (.viewNotifications, { $0.togglePanel(.notifications) }),
        ]
        for (command, change) in changes {
            actions[command] = { [weak settings] in settings?.update(change) }
        }
        actions[.viewDoNotDisturb] = { [weak settings] in settings?.toggleDoNotDisturb() }
    }

    private func addTabs(_ tabs: TabsStore) {
        actions[.fileCloseTab] = { [weak tabs] in
            Task { [weak tabs] in
                await tabs?.closeShown()
            }
        }
        actions[.fileReopenClosedTab] = { [weak tabs] in
            Task { [weak tabs] in
                await tabs?.reopenClosed()
            }
        }
        actions[.windowNextTab] = { [weak tabs] in tabs?.step(1) }
        actions[.windowPreviousTab] = { [weak tabs] in tabs?.step(-1) }
        actions[.windowPinTab] = { [weak tabs] in
            if let tabs, let shown = tabs.shown {
                tabs.setPinned(shown, !tabs.isPinned(shown))
            }
        }
    }

    private func addGroups(_ tabs: TabsStore) {
        let works: [(CommandId, @MainActor (TabsStore) -> Void)] = [
            (.windowSplitRight, { $0.split($0.shown, .right) }), (.windowSplitDown, { $0.split($0.shown, .down) }),
            (.windowFocusLeftGroup, { $0.focusGroup(at: 0) }), (.windowFocusRightGroup, { $0.focusGroup(at: 1) }),
            (.windowFocusNextGroup, { $0.stepGroup(1) }), (.windowFocusPreviousGroup, { $0.stepGroup(-1) }),
            (
                .windowMoveTabToOtherGroup,
                { tabs in
                    if let shown = tabs.shown {
                        tabs.moveToOtherGroup(shown, from: tabs.groups.focused.id)
                    }
                }
            ),
            (
                .windowCloseGroup,
                { tabs in
                    Task {
                        await tabs.closeGroup(tabs.groups.focused.id)
                    }
                }
            ),
        ]
        for (command, work) in works {
            actions[command] = { [weak tabs] in
                if let tabs {
                    work(tabs)
                }
            }
        }
    }

    private func addTexts(_ window: MainWindow) {
        actions[.fileNewFile] = { [weak window] in window?.tabs.newUntitled() }
        let works: [(CommandId, @MainActor (FilesInEditor) async -> Void)] = [
            (.fileSave, { await $0.save() }), (.fileSaveAll, { await $0.saveAll() }),
            (.fileRevert, { await $0.revert() }),
        ]
        for (command, work) in works {
            actions[command] = { [weak window] in
                guard let texts = window?.texts else {
                    return
                }
                Task {
                    await work(texts)
                }
            }
        }
    }

    /// Whatever has the keyboard does these: a field, or later an editor with a history of its own.
    static let typing: [CommandId: @MainActor () -> Void] = [
        .editUndo: { CommandRunner.send(Selector(("undo:"))) },
        .editRedo: { CommandRunner.send(Selector(("redo:"))) },
        .editDelete: { CommandRunner.send(#selector(NSText.delete(_:))) },
        .editSelectAll: { CommandRunner.send(#selector(NSText.selectAll(_:))) },
    ]

    private static func send(_ action: Selector) {
        NSApplication.shared.sendAction(action, to: nil, from: nil)
    }

    public func has(_ command: CommandId) -> Bool {
        actions[command] != nil
    }

    public func run(_ command: CommandId) {
        actions[command]?()
    }
}
