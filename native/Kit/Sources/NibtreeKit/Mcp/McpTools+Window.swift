/// The tools of the categories App and Workspace.
extension McpTools {
    /// The panels that show something in this app. A part that brings one adds its name.
    static let panels: [(word: String, panel: SidePanel)] = [("changes", .changes), ("files", .files)]

    /// Every command of the menu bar, by the names of the current app.
    static let commands = CommandId.allCases.filter(\.isInMenuBar)

    static let window: [McpTool] = [
        McpTool(
            "get_app_state", "Get App State", in: "App", .reads,
            "Describes what the Nibtree window shows now: workspace folders, repositories, the active repository with "
                + "its branch and change counts, open tabs, panels, theme and any open dialog. Call it first to see "
                + "where things stand."
        ) { window, _ in window.state },
        McpTool(
            "list_menu_commands", "List Menu Commands", in: "App", .reads,
            "Lists every command of the app's menu bar with its menu path, shortcut and whether it is enabled, checked "
                + "or shown right now. Use it to find the action name for run_menu_command."
        ) { window, _ in .object(["commands": .array(window.menuCommands.map(\.json))]) },
        McpTool(
            "run_menu_command", "Run Menu Command", in: "App", .writes,
            "Runs a menu bar command exactly like a click on it, so every feature in the menus is reachable. Commands "
                + "that open dialogs or ask for confirmation wait for the user in the app; the call returns right "
                + "away.",
            McpSchema.object(
                [
                    "action": McpSchema.word(
                        "The menu action, as list_menu_commands names it, for example \"git.fetch\" or "
                            + "\"view.terminal\".", of: commands.map(\.rawValue))
                ], needs: ["action"])
        ) { window, arguments in try await window.runMenuCommand(arguments) },
        McpTool(
            "show_panel", "Show Panel", in: "App", .reads,
            "Shows or hides a part of the window: the Changes sidebar or the Files panel.",
            McpSchema.object(
                [
                    "panel": McpSchema.word("The panel to show or hide.", of: panels.map(\.word)),
                    "visible": McpSchema.flag("False hides the panel. Defaults to true.", usual: true),
                ], needs: ["panel"])
        ) { window, arguments in try window.showPanel(arguments) },
        McpTool(
            "close_dialog", "Close Dialog", in: "App", .reads,
            "Closes the dialog or popup on top of the window (Settings, Go to File, a Git dialog...), like pressing "
                + "Escape. Questions the app asks the user, such as confirmations, are left for the user to answer."
        ) { window, _ in try window.closeDialog() },
        McpTool(
            "set_active_repository", "Set Active Repository", in: "Workspace", .reads,
            "Makes one of the open repositories the active one, which the Git menu, the Log and the Branches panel act "
                + "on.",
            McpSchema.object(
                ["repoPath": McpSchema.path("Absolute path of the repository root, as get_app_state lists it.")],
                needs: ["repoPath"])
        ) { window, arguments in try await window.setActiveRepository(arguments) },
    ]
}

extension McpWindow {
    fileprivate func runMenuCommand(_ arguments: McpArguments) async throws -> JSONValue {
        let action = try arguments.neededWord("action", of: McpTools.commands.map(\.rawValue))
        // The menu waits behind a dialog.
        if let dialog {
            throw McpToolError("A dialog is open in the app (\(dialog.kind)); it waits for the user or close_dialog")
        }
        // Find and the Code menu act on the editor with the keyboard.
        if CommandId(rawValue: action)?.isEditorCommand == true, !menuInputs().editor.isFocused,
            let editor = texts.editor(of: tabs.shown)
        {
            editor.focus(in: tabs.groups.focused.id)
            _ = try await wait(.milliseconds(300)) { menuInputs().editor.isFocused }
        }
        guard let item = menuCommands.first(where: { $0.command.rawValue == action }) else {
            throw McpToolError("\"\(action)\" is not in this window's menus")
        }
        guard item.isVisible, item.isEnabled else {
            throw McpToolError("\(item.menuPath) > \(item.label) is not available right now")
        }
        // After the answer: the command may close this window.
        Task {
            self.run(item.command)
        }
        return .object([
            "action": .string(action), "label": .string(item.label), "menuPath": .string(item.menuPath),
            "started": .bool(true),
            "note": .string("Dialogs and confirmations it opens wait for the user in the app."),
        ])
    }

    fileprivate func showPanel(_ arguments: McpArguments) throws -> JSONValue {
        let word = try arguments.neededWord("panel", of: McpTools.panels.map(\.word))
        let isVisible = try arguments.flag("visible") ?? true
        guard !workspace.folders.isEmpty else {
            throw McpToolError("No folder is open in Nibtree")
        }
        if let panel = McpTools.panels.first(where: { $0.word == word })?.panel {
            settings.update { state in
                if isVisible {
                    state.showPanel(panel)
                } else {
                    state.hidePanel(panel)
                }
            }
        }
        return .object(["panel": .string(word), "visible": .bool(isVisible)])
    }

    fileprivate func closeDialog() throws -> JSONValue {
        guard let dialog else {
            return .object(["closed": .null])
        }
        guard let close = dialog.close else {
            throw McpToolError("The app is asking the user \"\(dialog.title ?? "")\"; it waits for their answer")
        }
        close()
        return .object(["closed": .string(dialog.kind)])
    }

    fileprivate func setActiveRepository(_ arguments: McpArguments) async throws -> JSONValue {
        let repoPath = try arguments.neededPath("repoPath")
        guard let repository = workspace.repositories.first(where: { WorkspacePaths.isSame($0.root, repoPath) }) else {
            throw McpToolError("Not an open repository; get_app_state lists them under repositories")
        }
        await workspace.setActiveRepository(root: repository.root)
        return .object(["activeRepository": .maybe(workspace.activeRepository?.root)])
    }
}
