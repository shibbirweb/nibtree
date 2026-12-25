import AppKit
import NibtreeKit

/// What the commands do in one window (`HANDLERS` in `src/lib/menu/menuActions.ts`). A command that is not in here is
/// grey in the menu bar; `CommandId.waiting` says which part of the plan brings it.
@MainActor
public final class CommandRunner {
    private var actions: [CommandId: @MainActor () -> Void] = [:]
    /// Keys that do something else until their command works: Cmd+W closes the window while there are no tabs.
    private static let standIns: [CommandId: CommandId] = [.fileCloseTab: .fileCloseWindow]

    init(window: MainWindow) {
        actions = Self.typing.merging(HelpLink.commands) { _, link in link }
        addFolders(window)
        addLooks(window.settings)
        addPanels(window.settings)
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
        actions[.fileCloseFolder] = { [weak window] in window?.store.closeWorkspace() }
        actions[.fileCloseWindow] = { [weak window] in window?.performClose(nil) }
    }

    private func addLooks(_ settings: SettingsStore) {
        let themes: [(CommandId, ThemeSetting)] = [
            (.viewThemeLight, .light), (.viewThemeDark, .dark), (.viewThemeSystem, .system),
        ]
        for (command, theme) in themes {
            actions[command] = { [weak settings] in settings?.set(Preferences.theme, to: theme) }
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
            (.viewLeftActivityBar, { $0.toggleActivityBar(.left) }),
            (.viewRightActivityBar, { $0.toggleActivityBar(.right) }),
        ]
        for (command, change) in changes {
            actions[command] = { [weak settings] in settings?.update(change) }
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

    /// What the key of a command that does not work yet runs meanwhile, if anything.
    func standIn(for command: CommandId) -> CommandId? {
        has(command) ? nil : Self.standIns[command]
    }
}

/// Pages of the project that a command opens in the browser (`src/lib/update/releases.ts`).
enum HelpLink: String {
    case star = "https://github.com/shibbirweb/nibtree"
    case releaseNotes = "https://github.com/shibbirweb/nibtree/releases"
    case docs = "https://github.com/shibbirweb/nibtree/wiki"
    case shortcuts = "https://github.com/shibbirweb/nibtree/wiki/Keyboard-Shortcuts"

    @MainActor
    func open() {
        if let url = URL(string: rawValue) {
            NSWorkspace.shared.open(url)
        }
    }

    static var commands: [CommandId: @MainActor () -> Void] {
        [
            .helpDocs: { HelpLink.docs.open() },
            .helpReleaseNotes: { HelpLink.releaseNotes.open() },
            .helpStar: { HelpLink.star.open() },
        ]
    }
}
