extension CommandId {
    /// Items that are grey whatever the window shows, by the part of the plan (`docs/plans/tasks/nibtree-native`) that
    /// brings what they do. That part takes them out of here and gives them to `CommandRunner`; a test finds one that
    /// is in neither place.
    public static let waiting: [CommandId: Int] = {
        let parts: [(Int, [CommandId])] = [
            (10, [.viewChanges, .viewSidebar, .viewLeftActivityBar, .viewRightActivityBar]),
            (12, [.viewNotifications, .viewDoNotDisturb]),
            (14, [.viewFilesPanel, .viewFileIconsOff, .viewFileIconsMinimal, .viewFileIconsMaterial]),
            (16, [.fileCloseTab, .fileReopenClosedTab, .windowNextTab, .windowPreviousTab, .windowPinTab]),
            (17, [.fileNewFile, .fileSave, .fileSaveAll, .fileRevert]),
            (18, [
                .windowSplitRight, .windowSplitDown, .windowMoveTabToOtherGroup, .windowFocusLeftGroup,
                .windowFocusRightGroup, .windowFocusNextGroup, .windowFocusPreviousGroup, .windowCloseGroup,
            ]),
            (21, [
                .codeLineComment, .codeBlockComment, .codeDuplicate, .codeDeleteLine, .codeJoinLines, .codeMoveLineUp,
                .codeMoveLineDown, .codeIndent, .codeUnindent, .codeToggleCase, .codeSortLines, .codeGoToLine,
                .codeSelectNextOccurrence, .viewDetectIndentation,
            ]),
            (22, [.viewWordWrap]),
            (23, [
                .codeExpand, .codeCollapse, .codeExpandAll, .codeCollapseAll, .viewStickyScroll, .viewMinimap,
            ]),
            (24, [.editFind, .editReplace, .editFindNext, .editFindPrevious, .editSelectAllOccurrences]),
            (25, [
                .editGoToFile, .editRecentFiles, .editSearchEverywhere, .viewCommandPalette, .searchFiles,
                .commandsClearRecent,
            ]),
            (26, [.editFindInFiles, .editReplaceInFiles, .editGoToClass, .editGoToSymbol]),
            (27, [.editNavigationBar, .navGoBack, .navGoForward]),
            (28, [.gitShowLocalChanges, .gitFileAdd]),
            (29, [.gitCommit, .gitFileCommit]),
            (30, [.gitFetchCurrent, .gitFetch, .gitForcePush]),
            (31, [.gitFileShowDiff]),
            (32, [.gitLinesStage, .gitLinesUnstage, .gitLinesDiscard]),
            (34, [.gitFileAnnotate]),
            (35, [.viewLog, .gitShowLog]),
            (36, [.gitCherryPick]),
            (37, [.viewBranches, .gitNewBranch, .gitNewTag]),
            (38, [.gitBranches]),
            (39, [.gitResolveConflicts, .gitContinueOp, .gitAbortOp, .gitSkipCommit]),
            (42, [.gitStash, .gitUnstash, .gitShelve, .gitShowShelf]),
            (43, [
                .gitPush, .gitPull, .gitUpdateProject, .gitMerge, .gitRebase, .gitResetHead, .gitRollback,
                .gitFileRollback,
            ]),
            (44, [
                .gitClone, .gitManageRemotes, .gitOpenRemote, .gitPatchCreate, .gitPatchCreateFromCommit,
                .gitPatchApply, .gitPatchApplyClipboard,
            ]),
            (45, [
                .gitUndoLast, .gitShowReflog, .gitBisectStart, .gitBisectGood, .gitBisectBad, .gitBisectSkip,
                .gitBisectReset, .gitFileHistory, .gitFileHistorySelection,
            ]),
            (46, [.gitInteractiveRebase]),
            (47, [.gitWorktreeNew, .gitWorktreeShow, .gitWorktreePrune]),
            (48, [
                .gitSubmoduleInit, .gitSubmoduleUpdate, .gitSubmoduleUpdateRemote, .gitSubmoduleSync,
                .gitSubmoduleAdd, .gitSubmoduleRemove, .gitSubmoduleOpen, .gitLfsTrack, .gitLfsUntrack, .gitLfsPull,
                .gitLfsFetch, .gitLfsPrune, .gitLfsInstall,
            ]),
            (49, [.viewTerminal, .terminalNew]),
            (51, [.viewScripts, .viewGitConsole, .gitShowConsole]),
            (52, [.appSettings]),
            (53, [.appAbout, .settingsKeyboardShortcuts]),
            (54, [.viewMarkdownEditor, .viewMarkdownSplit]),
            (55, [.viewMarkdownPreview]),
            (57, [
                .fileCompareWithClipboard, .fileCompareWith, .fileLocalHistory, .fileRecentlyDeleted,
                .gitFileCompareRevision, .gitFileCompareBranch,
            ]),
            (58, [.viewAiPanel, .viewAiNewAgent]),
            (59, [.viewAiNewTask]),
            (60, [
                .gitGithubShare, .gitGithubSyncFork, .gitGithubCreateGist, .gitGithubOpen,
                .gitGithubCreatePullRequest, .gitGithubPullRequests, .gitGithubCopyLink,
            ]),
            (61, [.helpMcpTools]),
            (63, [.appCheckForUpdates, .helpWhatsNew, .helpReportBug, .helpRequestFeature]),
        ]
        var waiting: [CommandId: Int] = [:]
        for (part, commands) in parts {
            for command in commands {
                waiting[command] = part
            }
        }
        return waiting
    }()

    /// Clear Cache gives back the memory of the current app's web view. There is none here, so the item is not shown.
    public static let leftOut: Set<CommandId> = [.viewClearCache]
}
