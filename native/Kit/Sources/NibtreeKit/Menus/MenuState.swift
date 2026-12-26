/// How an item of the menu bar is now.
public struct MenuItemState: Hashable, Sendable {
    public var isEnabled: Bool
    /// Nil for an item without a check mark.
    public let isChecked: Bool?
    /// Its words now, when they change.
    public let text: String?
    /// False takes the item out of the menu.
    public let isVisible: Bool

    init(_ isEnabled: Bool, checked: Bool? = nil, text: String? = nil, visible: Bool = true) {
        self.isEnabled = isEnabled
        isChecked = checked
        self.text = text
        isVisible = visible
    }
}

/// Which items are on, checked, renamed or gone in a window (`src/lib/menu/menuState.ts`).
public struct MenuState: Equatable, Sendable {
    /// An item that is always the same has no entry.
    var items: [CommandId: MenuItemState] = [:]

    public subscript(command: CommandId) -> MenuItemState? {
        get { items[command] }
        set { items[command] = newValue }
    }

    public func isEnabled(_ command: CommandId) -> Bool {
        items[command]?.isEnabled ?? true
    }

    public func isVisible(_ command: CommandId) -> Bool {
        items[command]?.isVisible ?? true
    }

    /// Whether something shows that depends on these items; on none, it always does.
    public func isShown(with commands: [CommandId]) -> Bool {
        commands.isEmpty || commands.contains { isVisible($0) }
    }

    private mutating func enable(_ commands: [CommandId], if isEnabled: Bool) {
        for command in commands {
            items[command] = MenuItemState(isEnabled)
        }
    }

    public init(_ inputs: MenuInputs) {
        enable(
            [.editFind, .editReplace, .editFindNext, .editFindPrevious, .editSelectAllOccurrences],
            if: inputs.editor.isFocused)
        guard inputs.mode == .app else {
            return
        }
        setFile(inputs)
        enable(
            [
                .editFindInFiles, .editReplaceInFiles, .editGoToFile, .editRecentFiles, .editNavigationBar,
                .editGoToClass, .editGoToSymbol, .editSearchEverywhere,
            ], if: inputs.folderCount > 0)
        setPanels(inputs)
        setLooks(inputs)
        // The rest of the Code menu also works in an editor that cannot be typed in.
        enable(
            [
                .codeLineComment, .codeBlockComment, .codeDuplicate, .codeDeleteLine, .codeJoinLines, .codeMoveLineUp,
                .codeMoveLineDown, .codeIndent, .codeUnindent, .codeToggleCase, .codeSortLines,
            ], if: inputs.editor.isInText && inputs.editor.isWritable)
        enable(
            [
                .codeExpand, .codeCollapse, .codeExpandAll, .codeCollapseAll, .codeGoToLine,
                .codeSelectNextOccurrence,
            ], if: inputs.editor.isInText)
        setGit(inputs)
        setTabs(inputs)
        items[.helpMcpTools] = MenuItemState(true)
    }

    private mutating func setFile(_ inputs: MenuInputs) {
        let isOpen = inputs.folderCount > 0
        let file = inputs.editorFile
        let isEditable = file?.isEditable ?? false
        enable([.fileNewFile, .fileAddFolder, .fileSaveWorkspace, .fileRecentlyDeleted], if: isOpen)
        items[.fileClearRecent] = MenuItemState(inputs.hasRecent)
        items[.fileSave] = MenuItemState(isEditable && (file?.isDirty ?? false))
        items[.fileSaveAll] = MenuItemState(inputs.dirtyCount > 0)
        items[.fileRevert] = MenuItemState(isEditable)
        // Also for a file that was deleted: its tab still shows its versions.
        let isOnDisk = file.map { !$0.isUntitled } ?? false
        enable([.fileCompareWithClipboard, .fileCompareWith, .fileLocalHistory], if: isOpen && isOnDisk)
        items[.fileCloseTab] = MenuItemState(isOpen && [.file, .diff].contains(inputs.shownView))
        items[.fileReopenClosedTab] = MenuItemState(isOpen && inputs.closedTabCount > 0)
        items[.fileCloseFolder] = MenuItemState(
            isOpen, text: inputs.folderCount > 1 ? "Close Workspace" : "Close Folder")
    }

    private mutating func setPanels(_ inputs: MenuInputs) {
        let isOpen = inputs.folderCount > 0
        let shown: [(CommandId, Bool)] = [
            (.viewChanges, inputs.shownPanels.contains(.changes)),
            (.viewBranches, inputs.shownPanels.contains(.branches)),
            (.viewScripts, inputs.shownPanels.contains(.scripts)),
            (.viewFilesPanel, inputs.shownPanels.contains(.files)),
            (.viewAiPanel, inputs.shownPanels.contains(.ai)),
            (.viewNotifications, inputs.shownPanels.contains(.notifications)),
            (.viewLog, inputs.isLogShown),
            (.viewSidebar, inputs.isLeftSideOpen),
            (.viewLeftActivityBar, inputs.isLeftBarVisible),
            (.viewRightActivityBar, inputs.isRightBarVisible),
            (.viewTerminal, inputs.isTerminalOpen),
        ]
        for (command, isShown) in shown {
            items[command] = MenuItemState(isOpen, checked: isOpen && isShown)
        }
        items[.viewAiNewAgent] = MenuItemState(isOpen)
        items[.viewAiNewTask] = MenuItemState(isOpen && inputs.repository != nil)
        let hasConsole = isOpen && inputs.gitConsole
        items[.viewGitConsole] = MenuItemState(
            hasConsole, checked: hasConsole && inputs.isGitConsoleOpen, visible: inputs.gitConsole)
        items[.gitShowConsole] = MenuItemState(hasConsole, visible: inputs.gitConsole)
    }

    /// What follows a setting, and how a Markdown file shows.
    private mutating func setLooks(_ inputs: MenuInputs) {
        let markdown = inputs.editorFile?.markdownMode
        let modes: [(CommandId, MarkdownViewMode)] = [
            (.viewMarkdownEditor, .editor), (.viewMarkdownSplit, .split), (.viewMarkdownPreview, .preview),
        ]
        for (command, mode) in modes {
            items[command] = MenuItemState(markdown != nil, checked: markdown == mode)
        }
        let checks: [(CommandId, Bool)] = [
            (.viewWordWrap, inputs.wordWrap),
            (.viewStickyScroll, inputs.stickyScroll),
            (.viewMinimap, inputs.minimap),
            (.viewDetectIndentation, inputs.detectIndentation),
            (.viewDoNotDisturb, inputs.doNotDisturb),
            (.viewFileIconsOff, inputs.fileIcons == .off),
            (.viewFileIconsMinimal, inputs.fileIcons == .minimal),
            (.viewFileIconsMaterial, inputs.fileIcons == .material),
            (.viewThemeLight, inputs.theme == .light),
            (.viewThemeDark, inputs.theme == .dark),
            (.viewThemeSystem, inputs.theme == .system),
        ]
        for (command, isOn) in checks {
            items[command] = MenuItemState(true, checked: isOn)
        }
        items[.viewClearCache] = MenuItemState(true)
    }

    private mutating func setTabs(_ inputs: MenuInputs) {
        let hasTabs = inputs.tabCount > 0
        let isFile = inputs.folderCount > 0 && inputs.shownView == .file && hasTabs
        enable([.windowNextTab, .windowPreviousTab], if: hasTabs)
        items[.windowPinTab] = MenuItemState(isFile, text: inputs.isTabPinned ? "Unpin Tab" : "Pin Tab")
        let groups = inputs.groups
        let isOn = inputs.folderCount > 0 && groups.isEnabled
        let isSplit = isOn && groups.count > 1
        enable([.windowSplitRight, .windowSplitDown], if: isOn && groups.canSplit)
        items[.windowMoveTabToOtherGroup] = MenuItemState(isFile && groups.isEnabled)
        items[.windowFocusLeftGroup] = MenuItemState(isSplit && groups.focusedIndex != 0)
        // With one group it splits the tab on screen to the right.
        items[.windowFocusRightGroup] = MenuItemState(
            isSplit ? groups.focusedIndex != 1 : isOn && groups.canSplit)
        enable([.windowFocusNextGroup, .windowFocusPreviousGroup, .windowCloseGroup], if: isSplit)
    }
}
