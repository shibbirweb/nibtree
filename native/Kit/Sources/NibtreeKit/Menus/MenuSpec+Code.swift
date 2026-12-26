extension MenuSpec {
    /// What changes or folds the text of the code editor.
    static var code: TopMenu {
        TopMenu(
            "Code",
            [
                .item(.codeLineComment, "Comment with Line Comment", "CmdOrCtrl+/"),
                .item(.codeBlockComment, "Comment with Block Comment", "CmdOrCtrl+Alt+/"),
                .line,
                .item(.codeDuplicate, "Duplicate Line or Selection", "CmdOrCtrl+Shift+D"),
                .item(.codeDeleteLine, "Delete Line", "Shift+CmdOrCtrl+K"),
                .item(.codeJoinLines, "Join Lines", "Ctrl+Shift+J"),
                .item(.codeMoveLineUp, "Move Line Up", "Alt+Up"),
                .item(.codeMoveLineDown, "Move Line Down", "Alt+Down"),
                .line,
                .item(.codeIndent, "Indent Line", "CmdOrCtrl+]"),
                .item(.codeUnindent, "Unindent Line", "CmdOrCtrl+["),
                .line,
                .item(.codeToggleCase, "Toggle Case", "CmdOrCtrl+Shift+U"),
                .item(.codeSortLines, "Sort Lines"),
                .line,
                .submenu(
                    "Folding",
                    [
                        .item(.codeExpand, "Expand", "CmdOrCtrl+Alt+]"),
                        .item(.codeCollapse, "Collapse", "CmdOrCtrl+Alt+["),
                        .item(.codeExpandAll, "Expand All", "Ctrl+Alt+]"),
                        .item(.codeCollapseAll, "Collapse All", "Ctrl+Alt+["),
                    ]),
                .line,
                .item(.codeGoToLine, "Go to Line...", "CmdOrCtrl+L"),
                .item(.codeSelectNextOccurrence, "Select Next Occurrence", "CmdOrCtrl+D"),
            ])
    }
}
