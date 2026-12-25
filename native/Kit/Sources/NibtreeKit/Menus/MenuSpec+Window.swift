extension MenuSpec {
    static func window(_ mode: MenuMode) -> TopMenu {
        let first: [MenuEntry] = [.system(.minimize), .system(.zoom, "Zoom"), .line]
        let last: [MenuEntry] = [.line, .system(.bringAllToFront, "Bring All to Front")]
        let tabs: [MenuEntry] = [
            .item(.windowNextTab, "Next Tab", "Cmd+Shift+]"),
            .item(.windowPreviousTab, "Previous Tab", "Cmd+Shift+["),
            .item(.windowPinTab, "Pin Tab"),
            .line,
            .item(.windowSplitRight, "Split Right", "CmdOrCtrl+\\"),
            .item(.windowSplitDown, "Split Down"),
            .item(.windowMoveTabToOtherGroup, "Move Tab to Next Group"),
            .item(.windowFocusLeftGroup, "Focus First Group", "CmdOrCtrl+1"),
            .item(.windowFocusRightGroup, "Focus Second Group", "CmdOrCtrl+2"),
            .item(.windowFocusNextGroup, "Focus Next Group"),
            .item(.windowFocusPreviousGroup, "Focus Previous Group"),
            .item(.windowCloseGroup, "Close Group"),
        ]
        // Cmd+W closes the merge tool's window, which asks before it drops the result.
        return TopMenu("Window", role: .window, first + (mode == .app ? tabs : [.system(.closeWindow)]) + last)
    }

    static func help(_ mode: MenuMode, _ appName: String) -> TopMenu {
        let first: [MenuEntry] = [
            .item(.helpDocs, "\(appName) Help"),
            .item(.helpShortcuts, "Keyboard Shortcuts"),
            .item(.helpWhatsNew, "What's New"),
            .item(.helpReleaseNotes, "Release Notes"),
        ]
        let tools: [MenuEntry] = mode == .app ? [.line, .item(.helpMcpTools, "Available MCP Tools...")] : []
        let last: [MenuEntry] = [
            .line,
            .item(.helpReportBug, "Report a Bug..."),
            .item(.helpRequestFeature, "Request a Feature..."),
            .item(.helpStar, "Star on GitHub"),
        ]
        return TopMenu("Help", role: .help, first + tools + last)
    }
}
