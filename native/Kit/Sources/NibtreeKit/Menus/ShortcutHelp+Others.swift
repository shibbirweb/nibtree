extension ShortcutHelp {
    private static func row(_ label: String, _ keys: String..., in context: String = "") -> ShortcutHelpRow {
        ShortcutHelpRow(label: label, keys: keys.map(KeyText.symbols), context: context)
    }

    /// Written as it is: a click, or a sign that is typed.
    private static func row(_ label: String, plain keys: String..., in context: String = "") -> ShortcutHelpRow {
        ShortcutHelpRow(label: label, keys: keys, context: context)
    }

    /// The shortcuts no menu shows. A command whose keys were removed has no row.
    static func others(_ custom: CustomKeys) -> [ShortcutHelpSection] {
        func command(_ id: CommandId, _ label: String, in context: String = "") -> [ShortcutHelpRow] {
            let usual = CommandRegistry.commands.first { $0.id == id }
            return usual?.keys(custom).map { [row(label, $0, in: context)] } ?? []
        }
        var navigation = [row("Search Everywhere", plain: "⇧ ⇧", in: "Press Shift twice")]
        navigation += command(.searchFiles, "Search Everywhere: Files")
        navigation += command(.navGoBack, "Go Back")
        navigation += command(.navGoForward, "Go Forward")
        navigation += command(.windowNextTab, "Next Tab")
        navigation += command(.windowPreviousTab, "Previous Tab")
        navigation += command(.viewChanges, "Show Changes", in: "Outside a text editor")
        var recentFiles = command(.editRecentFiles, "Show edited files only", in: "Pressed again in Recent Files")
        recentFiles += [
            row("Open to the side", "CmdOrCtrl+Enter", in: "In Recent Files, with the split editor on"),
            row("Remove from the list", "Delete", "Cmd+Backspace", in: "In Recent Files"),
        ]
        var terminal = command(.viewTerminal, "Show or hide the terminal")
        terminal += command(.terminalNew, "New terminal")
        terminal += [
            row("Copy / Paste", "Cmd+C", "Cmd+V", in: "In a terminal"),
            row("Stop the running command", "Ctrl+C", in: "In a terminal or the Run tab"),
            row("Find in the terminal", "Cmd+F", in: "In a terminal"),
            row("Split the terminal", "Cmd+\\", in: "In a panel terminal"),
            row("Open a file path or link", plain: "⌘ click", in: "In a terminal"),
        ]
        var sections = [ShortcutHelpSection(title: "Search and navigation", rows: navigation), quickOpen]
        sections.append(ShortcutHelpSection(title: "Recent Files", rows: recentFiles))
        sections += editing
        sections.append(ShortcutHelpSection(title: "Terminal", rows: terminal))
        sections.append(dialogs)
        return sections
    }

    private static let quickOpen = ShortcutHelpSection(
        title: "Quick Open",
        rows: [
            row("Run a command", plain: ">", in: "Typed first in Quick Open"),
            row("Go to a line (and column)", plain: ":", in: "Typed first in Quick Open"),
            row("Go to a symbol in the file", plain: "@", in: "Typed first in Quick Open"),
            row("Go to a symbol in the workspace", plain: "#", in: "Typed first in Quick Open"),
            row("List the prefixes", plain: "?", in: "Typed first in Quick Open"),
            row(
                "Open to the side", "CmdOrCtrl+Enter", in: "On a file in Quick Open, with the split editor on"),
        ])

    private static let dialogs = ShortcutHelpSection(
        title: "Dialogs and lists",
        rows: [
            row("Close a dialog, popup or menu", "Escape"), row("Confirm", "Enter"),
            row("Move in a list", "Up", "Down"), row("Open a context menu", "Shift+F10"),
        ])

    private static let editing: [ShortcutHelpSection] = [
        ShortcutHelpSection(
            title: "Navigation Bar",
            rows: [
                row("Pick an entry", "Up", "Down", in: "In a Navigation Bar popup; type to filter"),
                row("Go into a folder", "Right", "Enter", in: "In a Navigation Bar popup"),
                row("Go to the folder above", "Left", in: "In a Navigation Bar popup"),
                row(
                    "Open to the side", "CmdOrCtrl+Enter",
                    in: "On a file in a Navigation Bar popup, with the split editor on"),
                row("Clear the filter, then close", "Escape", in: "In a Navigation Bar popup"),
            ]),
        ShortcutHelpSection(
            title: "Editor",
            rows: [
                row("Add a cursor", plain: "⌥⇧ click", in: "In a text editor"),
                row("Column selection", plain: "⌥ drag", in: "In a text editor"),
                row("Code completion", "Ctrl+Space", in: "In the file editor"),
                row("Undo / Redo", "CmdOrCtrl+Z", "Shift+CmdOrCtrl+Z"),
                row("Save", "CmdOrCtrl+S"),
                row(
                    "Change the font size", plain: "⌘ + scroll", in: "When turned on in Settings > Editor"),
            ]),
        ShortcutHelpSection(
            title: "Markdown",
            rows: [
                row("Bold", "CmdOrCtrl+B", in: "In the Markdown editor and Preview"),
                row("Italic", "CmdOrCtrl+I", in: "In the Markdown editor and Preview"),
                row("Link", "CmdOrCtrl+K", in: "In the Markdown editor and Preview"),
                row("Open a link", plain: "⌘ click", in: "In the Markdown Preview"),
            ]),
        ShortcutHelpSection(
            title: "Files panel",
            rows: [
                row(
                    "Cut / Copy / Paste files", "CmdOrCtrl+X", "CmdOrCtrl+C", "CmdOrCtrl+V", in: "In the Files panel"),
                row("Duplicate", "CmdOrCtrl+D", in: "In the Files panel"),
                row("Rename", "F2", "Shift+F6", in: "In the Files panel"),
                row("Move to Trash", "Cmd+Backspace", "Delete", in: "In the Files panel"),
                row("Select more rows", plain: "⌘ click", "⇧ click", "⇧↑", "⇧↓", in: "In the Files panel"),
                row("Copy instead of move", plain: "⌥ drag", in: "Dragging in the Files panel"),
            ]),
        ShortcutHelpSection(
            title: "Commit box",
            rows: [
                row("Commit", "CmdOrCtrl+Enter", in: "In the commit message"),
                row("Message history", "Cmd+E", "Up", in: "In the commit message; Up when it is empty"),
            ]),
        ShortcutHelpSection(
            title: "Merge tool and diffs",
            rows: [
                row("Next change or conflict", "F7"), row("Previous change or conflict", "Shift+F7"),
            ]),
    ]
}
