extension MenuSpec {
    /// What shows in the window, and how. A check mark means that it shows now.
    static var view: TopMenu {
        TopMenu(
            "View",
            [
                .item(.viewCommandPalette, "Command Palette...", "CmdOrCtrl+Shift+P"),
                .line,
                .check(.viewChanges, "Changes"),
                .check(.viewBranches, "Branches and Stashes", "CmdOrCtrl+Shift+E"),
                .check(.viewScripts, "Scripts"),
                .check(.viewLog, "Log", "CmdOrCtrl+Shift+L"),
                .check(.viewFilesPanel, "Files Panel", "CmdOrCtrl+B"),
                .check(.viewAiPanel, "AI Agents"),
                .item(.viewAiNewAgent, "New AI Agent..."),
                .item(.viewAiNewTask, "New AI Task..."),
                .check(.viewSidebar, "Sidebar", "CmdOrCtrl+Alt+B"),
                .check(.viewTerminal, "Terminal", "Ctrl+`"),
                .check(.viewGitConsole, "Git Console"),
                .check(.viewLeftActivityBar, "Left Activity Bar"),
                .check(.viewRightActivityBar, "Right Activity Bar"),
                .submenu(
                    "File Icons",
                    [
                        .check(.viewFileIconsOff, "No Icons"),
                        .check(.viewFileIconsMinimal, "Minimal"),
                        .check(.viewFileIconsMaterial, "Material Icons"),
                    ]),
                .check(.viewNotifications, "Notifications"),
                .check(.viewDoNotDisturb, "Do Not Disturb"),
                .item(.viewClearCache, "Clear Cache"),
                .line,
                .check(.viewWordWrap, "Word Wrap", "Alt+Z"),
                .check(.viewStickyScroll, "Sticky Scroll"),
                .check(.viewMinimap, "Minimap"),
                .check(.viewDetectIndentation, "Detect Indentation"),
                .submenu(
                    "Markdown",
                    [
                        .check(.viewMarkdownEditor, "Editor Only"),
                        .check(.viewMarkdownSplit, "Editor and Preview"),
                        .check(.viewMarkdownPreview, "Rich Editor"),
                    ]),
                .line,
                .submenu(
                    "Appearance",
                    [
                        .check(.viewThemeLight, "Light"),
                        .check(.viewThemeDark, "Dark"),
                        .check(.viewThemeSystem, "System"),
                    ]),
                .item(.viewZoomIn, "Zoom In", "CmdOrCtrl+="),
                .item(.viewZoomOut, "Zoom Out", "CmdOrCtrl+-"),
                .item(.viewZoomReset, "Reset Zoom", "CmdOrCtrl+0"),
                .line,
                .system(.fullScreen, "Enter Full Screen"),
            ])
    }
}
