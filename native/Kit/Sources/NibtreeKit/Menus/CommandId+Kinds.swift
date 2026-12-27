extension CommandId {
    /// Not in the menu bar: their keys work in the whole window.
    public static let appCommands: [CommandId] = [
        .navGoBack, .navGoForward, .terminalNew, .searchFiles, .commandsClearRecent, .settingsKeyboardShortcuts,
    ]

    /// They run in the code editor that has the keyboard (`EDITOR_ACTIONS`).
    public static let editorCommands: Set<CommandId> = [
        .editFind, .editReplace, .editFindNext, .editFindPrevious, .editSelectAllOccurrences, .codeLineComment,
        .codeBlockComment, .codeDuplicate, .codeDeleteLine, .codeJoinLines, .codeMoveLineUp, .codeMoveLineDown,
        .codeIndent, .codeUnindent, .codeToggleCase, .codeSortLines, .codeExpand, .codeCollapse, .codeExpandAll,
        .codeCollapseAll, .codeGoToLine, .codeSelectNextOccurrence,
    ]

    /// They also run while the find bar of an editor has the keyboard.
    public static let findCommands: [CommandId] = [
        .editFind, .editReplace, .editFindNext, .editFindPrevious, .editSelectAllOccurrences,
    ]

    /// Git items that only show something, open a link or talk to GitHub (`GIT_VIEW_ACTIONS`).
    static let gitViews: Set<CommandId> = [
        .gitUpdateProject, .gitShowLog, .gitShowConsole, .gitShowReflog, .gitShowShelf, .gitShowLocalChanges,
        .gitFileAnnotate, .gitFileShowDiff, .gitFileCompareRevision, .gitFileCompareBranch, .gitFileHistory,
        .gitFileHistorySelection, .gitWorktreeShow, .gitSubmoduleOpen, .gitOpenRemote, .gitClone, .gitGithubOpen,
        .gitGithubCreatePullRequest, .gitGithubPullRequests, .gitGithubCopyLink, .gitGithubCreateGist,
    ]

    /// What still works while a dialog asks something: typing in its fields, and the links of the Help menu.
    static let dialogCommands: Set<CommandId> = [
        .editUndo, .editRedo, .editDelete, .editSelectAll, .helpDocs, .helpReleaseNotes, .helpReportBug,
        .helpRequestFeature, .helpStar,
    ]

    public var isInMenuBar: Bool { !Self.appCommands.contains(self) }

    public var isEditorCommand: Bool { Self.editorCommands.contains(self) }

    public var worksInDialogs: Bool { Self.dialogCommands.contains(self) }

    /// A git command that cannot run while another one does.
    var waitsForGit: Bool { rawValue.hasPrefix("git.") && !Self.gitViews.contains(self) }
}
