import Testing

@testable import NibtreeKit

/// The cases of `menuSpec.test.ts` that the common file does not hold.
@Suite("Menu bar")
struct MenuSpecTests {
    @Test("the app calls itself by its own name")
    func name() {
        let menus = MenuSpec.menus()
        #expect(menus.map(\.text) == ["Nibtree Native", "File", "Edit", "View", "Code", "Git", "Window", "Help"])
        #expect(menus[0].entries.first == MenuEntry.item(.appAbout, "About Nibtree Native"))
        #expect(menus[0].entries.last == MenuEntry.system(.quit, "Quit Nibtree Native"))
        #expect(MenuSpec.menus(.mergeTool).map(\.text) == ["Nibtree Native", "Edit", "Window", "Help"])
    }

    @Test("has every command once, and each key once", arguments: [MenuMode.app, .mergeTool])
    func once(mode: MenuMode) {
        let items = MenuSpec.items(MenuSpec.menus(mode))
        #expect(Set(items.map(\.command)).count == items.count)
        let keys = items.compactMap(\.keys)
        #expect(Set(keys.compactMap { Keybinding(keys: $0) }).count == keys.count)
        if mode == .app {
            #expect(Set(items.map(\.command)) == Set(CommandId.allCases.filter(\.isInMenuBar)))
        }
    }

    @Test("Cmd+W closes a tab, and the window only in the merge tool")
    func closing() {
        let app = MenuSpec.menus().flatMap(\.entries)
        #expect(!app.contains(.system(.closeWindow)))
        #expect(app.contains(.item(.fileCloseTab, "Close Tab", "CmdOrCtrl+W")))
        #expect(MenuSpec.menus(.mergeTool).flatMap(\.entries).contains(.system(.closeWindow)))
    }

    @Test("a window's settings and repository become the menu's inputs")
    func inputs() {
        var preferences = Preferences()
        preferences[Preferences.theme] = .dark
        preferences[Preferences.wordWrap] = true
        let state = MenuState(MenuInputs(preferences))
        #expect(state[.viewThemeDark]?.isChecked == true)
        #expect(state[.viewThemeSystem]?.isChecked == false)
        #expect(state[.viewWordWrap]?.isChecked == true)
        #expect(state[.viewGitConsole]?.isVisible == false)
        #expect(!state.isEnabled(.fileCloseFolder))
        #expect(state.isEnabled(.fileOpenFolder))
    }
}

/// What works already: a command is in the list of the ones that wait, or here.
@Suite("Commands that wait for their part")
struct WaitingCommandsTests {
    @Test("the list and the commands that work are every command")
    func complete() {
        let working: Set<CommandId> = [
            .fileNewWindow, .fileOpenFolder, .fileOpenFolderNewWindow, .fileOpenWorkspace, .fileClearRecent,
            .fileAddFolder, .fileSaveWorkspace, .fileCloseFolder, .fileCloseWindow, .editUndo, .editRedo, .editDelete,
            .editSelectAll, .viewThemeLight, .viewThemeDark, .viewThemeSystem, .viewZoomIn, .viewZoomOut,
            .viewZoomReset, .viewChanges, .viewSidebar, .viewLeftActivityBar, .viewRightActivityBar, .helpDocs,
            .helpShortcuts, .helpReleaseNotes, .helpStar, .helpReportBug, .helpRequestFeature, .viewNotifications,
            .viewDoNotDisturb, .viewFilesPanel, .viewFileIconsOff, .viewFileIconsMinimal, .viewFileIconsMaterial,
            .fileCloseTab, .fileReopenClosedTab, .windowNextTab, .windowPreviousTab, .windowPinTab,
            .fileNewFile, .fileSave, .fileSaveAll, .fileRevert, .windowSplitRight, .windowSplitDown,
            .windowMoveTabToOtherGroup, .windowFocusLeftGroup, .windowFocusRightGroup, .windowFocusNextGroup,
            .windowFocusPreviousGroup, .windowCloseGroup, .codeLineComment, .codeBlockComment, .codeDuplicate,
            .codeDeleteLine, .codeJoinLines, .codeMoveLineUp, .codeMoveLineDown, .codeIndent, .codeUnindent,
            .codeToggleCase, .codeSortLines, .codeGoToLine, .codeSelectNextOccurrence, .viewDetectIndentation,
            .viewWordWrap, .codeExpand, .codeCollapse, .codeExpandAll, .codeCollapseAll,
            .viewStickyScroll, .viewMinimap, .editFind, .editReplace, .editFindNext, .editFindPrevious,
            .editSelectAllOccurrences, .editGoToFile, .editRecentFiles, .editSearchEverywhere, .viewCommandPalette,
            .searchFiles, .commandsClearRecent, .editGoToClass, .editGoToSymbol, .editFindInFiles,
            .editReplaceInFiles, .editNavigationBar, .navGoBack, .navGoForward, .gitShowLocalChanges,
            .gitFileAdd,
        ]
        let waiting = Set(CommandId.waiting.keys)
        #expect(waiting.isDisjoint(with: working))
        #expect(waiting.isDisjoint(with: CommandId.leftOut))
        let missing = CommandId.allCases.filter { id in
            !waiting.contains(id) && !working.contains(id) && !CommandId.leftOut.contains(id)
        }
        #expect(missing.isEmpty, "\(missing)")
        #expect(CommandId.waiting.values.allSatisfy { (13...69).contains($0) })
    }
}
