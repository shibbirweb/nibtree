/// The tools that open files and look at the editors.
extension McpTools {
    /// How much text `get_editor_text` gives when nobody says, and at most.
    static let usualText = 200_000
    static let mostText = 1_000_000

    private static let openTab = McpSchema.path(
        "Absolute path of an open file tab, or the untitled: path of a New File tab as get_app_state lists it. Leave "
            + "out for the tab on screen.")

    static let editor: [McpTool] = [
        McpTool(
            "open_file", "Open File", in: "Files", .reads,
            "Opens a file of an open workspace folder in an editor tab and shows it, optionally with the cursor on a "
                + "line.",
            McpSchema.object(
                [
                    "filePath": McpSchema.path("Absolute path of the file, inside an open workspace folder."),
                    "line": McpSchema.whole("1-based line to put the cursor on.", least: 1),
                    "column": McpSchema.whole("1-based column on that line. Defaults to 1.", least: 1),
                ], needs: ["filePath"])
        ) { window, arguments in try await window.openFile(arguments) },
        McpTool(
            "close_tab", "Close Tab", in: "Files", .reads,
            "Closes an editor tab. A tab with unsaved edits is not closed without the user: the app asks them first.",
            McpSchema.object(
                ["tabPath": McpSchema.path("The tab's path, as get_app_state lists it under tabs.")],
                needs: ["tabPath"])
        ) { window, arguments in try await window.closeTab(arguments) },
        McpTool(
            "get_editor_text", "Get Editor Text", in: "Files", .reads,
            "Returns the text of an open file tab as the editor holds it, unsaved edits included. Long text is cut at "
                + "maxChars.",
            McpSchema.object([
                "filePath": openTab,
                "maxChars": McpSchema.whole(
                    "Most characters to return. Defaults to \(usualText).", least: 1, most: mostText),
            ])
        ) { window, arguments in try await window.editorText(arguments) },
        McpTool(
            "get_editor_selection", "Get Editor Selection", in: "Files", .reads,
            "Returns the cursor position and selected text of an open file tab, with 1-based lines and columns.",
            McpSchema.object(["filePath": openTab])
        ) { window, arguments in try await window.editorSelection(arguments) },
        McpTool(
            "save_file", "Save File", in: "Files", .writes,
            "Saves the unsaved edits of an open file tab to disk, like File > Save.",
            McpSchema.object(["filePath": openTab])
        ) { window, arguments in try await window.saveFile(arguments) },
    ]
}

extension McpWindow {
    /// How long a file may take to come: less than the core waits for an answer.
    private static let readLimit = Duration.seconds(20)

    // MARK: Opening

    fileprivate func openFile(_ arguments: McpArguments) async throws -> JSONValue {
        let filePath = try files.toolPath(toOpen: arguments.neededPath("filePath"))
        let line = try arguments.whole("line", in: 1...10_000_000)
        let column = try arguments.whole("column", in: 1...1_000_000)
        let place = try await show(filePath, at: line.map { ($0 - 1, (column ?? 1) - 1) })
        return .object([
            "filePath": .string(filePath), "line": line == nil ? .null : .count(place.line), "opened": .bool(true),
        ])
    }

    /// Shows a file in a tab that stays, and returns once its text is on the screen with the caret at a place, counted
    /// from 0. It throws with what the tab says when that is not a text.
    @discardableResult
    func show(_ filePath: String, at place: (line: Int, column: Int)?) async throws -> EditorPlace {
        tabs.openFile(filePath, pin: true)
        let isShown = { @MainActor [tabs] in tabs.shownFile.map { WorkspacePaths.isSame($0, filePath) } ?? false }
        let changed = McpToolError("The file did not open (another tab came to the front in the app)")
        guard isShown() else {
            throw changed
        }
        if let file = texts.file(at: filePath) {
            await file.start().value
            if file.problem != nil {
                // It was gone when it was looked at last.
                await file.refresh()
            }
        }
        let groupId = tabs.groups.focused.id
        _ = try await wait(Self.readLimit) {
            !isShown() || texts.shownInstead(of: filePath) != nil
                || texts.editor(of: filePath)?.panes[groupId]?.isOnScreen == true
        }
        guard isShown() else {
            throw changed
        }
        if let words = texts.shownInstead(of: filePath) {
            throw McpToolError("The file is not shown as text. Its tab says: \(words)")
        }
        guard let editor = texts.editor(of: filePath), let pane = editor.panes[groupId], pane.isOnScreen else {
            throw McpToolError("The file is still loading; try again in a moment")
        }
        if let place {
            pane.show(line: place.line, column: place.column)
        }
        // Not under a dialog: what someone types into it would go to the file.
        if dialog == nil {
            editor.focus(in: groupId)
        }
        return pane.place
    }

    fileprivate func closeTab(_ arguments: McpArguments) async throws -> JSONValue {
        let tabPath = try arguments.neededText("tabPath")
        let isOpen = { @MainActor [tabs] in tabs.all.first { WorkspacePaths.isSame($0.path, tabPath) } }
        guard isOpen() != nil else {
            throw McpToolError("No tab has that path; get_app_state lists the tabs")
        }
        // The store asks about unsaved edits itself.
        let closed = try await unlessAsked { [tabs] in await tabs.close([tabPath]) }
        guard closed == nil || isOpen()?.isDirty == true else {
            return .object(["tabPath": .string(tabPath), "closed": .bool(closed == true)])
        }
        return .object([
            "tabPath": .string(tabPath), "closed": .bool(false), "asked": .bool(true),
            "note": .string("The tab has unsaved edits, so the app asks the user first."),
        ])
    }

    // MARK: The open texts

    /// The file or Untitled tab a tool acts on: the one given, else the one on the screen.
    private func fileTab(_ arguments: McpArguments) throws -> String {
        let text = try arguments.text("filePath")
        let given = try text.flatMap { TabKind(of: $0) == .untitled ? $0 : nil } ?? arguments.path("filePath")
        guard let tabPath = given ?? tabs.shown, [.file, .untitled].contains(TabKind(of: tabPath)) else {
            throw McpToolError(
                given == nil ? "No file tab is on screen; pass filePath or open_file first" : "Not an open file tab")
        }
        guard let tab = tabs.all.first(where: { WorkspacePaths.isSame($0.path, tabPath) }) else {
            throw McpToolError("That file is not open in a tab; open it with open_file first")
        }
        return tab.path
    }

    /// The editor of a tab, whose file is read when the tab did not show yet.
    private func editor(of tabPath: String) async throws -> (editor: OpenEditor, text: any EditorText) {
        texts.open(tabPath)
        _ = try await wait(Self.readLimit) {
            texts.shownInstead(of: tabPath) != nil || texts.editor(of: tabPath)?.text != nil
        }
        if let words = texts.shownInstead(of: tabPath) {
            throw McpToolError("That tab does not show text. It says: \(words)")
        }
        guard let editor = texts.editor(of: tabPath), let text = editor.text else {
            throw McpToolError("The editor is still loading; try again in a moment")
        }
        return (editor, text)
    }

    private func isDirty(_ tabPath: String) -> Bool {
        tabs.all.contains { $0.isDirty && WorkspacePaths.isSame($0.path, tabPath) }
    }

    fileprivate func editorText(_ arguments: McpArguments) async throws -> JSONValue {
        let tabPath = try fileTab(arguments)
        let most = try arguments.whole("maxChars", in: 1...McpTools.mostText) ?? McpTools.usualText
        let text = try await editor(of: tabPath).text.text
        let start = McpArguments.capped(text, at: most)
        return .object([
            "filePath": .string(tabPath), "dirty": .bool(isDirty(tabPath)), "length": .count(text.utf16.count),
            "lines": .count(EditorLines.count(in: text)), "truncated": .bool(start.isCut),
            "text": .string(start.text),
        ])
    }

    fileprivate func editorSelection(_ arguments: McpArguments) async throws -> JSONValue {
        let tabPath = try fileTab(arguments)
        let (editor, text) = try await editor(of: tabPath)
        guard let selection = editor.selection else {
            throw McpToolError("That tab did not show yet; open_file shows it")
        }
        let content = text.text
        let units = Array(content.utf16)
        let place = { (offset: Int) -> JSONValue in
            let place = EditorLines.place(of: offset, in: units)
            return .object(["line": .count(place.line), "column": .count(place.column)])
        }
        let (range, head) = (selection.range.clamped(to: 0..<units.count), selection.head)
        let anchor = head == range.lowerBound ? range.upperBound : range.lowerBound
        let marked: JSONValue = .object([
            "anchor": place(anchor), "head": place(head), "from": .count(range.lowerBound),
            "to": .count(range.upperBound), "text": .string(String(decoding: units[range], as: UTF16.self)),
        ])
        return .object([
            "filePath": .string(tabPath), "ranges": .array([marked]), "main": .number(0),
            "lineCount": .count(EditorLines.count(in: content)),
        ])
    }

    fileprivate func saveFile(_ arguments: McpArguments) async throws -> JSONValue {
        let tabPath = try fileTab(arguments)
        guard isDirty(tabPath) else {
            return .object([
                "filePath": .string(tabPath), "saved": .bool(false), "note": .string("No unsaved edits"),
            ])
        }
        _ = try await editor(of: tabPath)
        let asked = { (why: String) -> JSONValue in
            .object([
                "filePath": .string(tabPath), "saved": .bool(false), "asked": .bool(true), "note": .string(why),
            ])
        }
        if let untitled = texts.untitled(at: tabPath) {
            // Its dialog is one of macOS, which can stay open longer than a tool may take.
            Task {
                await untitled.save()
            }
            return asked("An Untitled tab has no file yet, so the app asks the user where to save it.")
        }
        guard let file = texts.file(at: tabPath) else {
            throw McpToolError("The editor is still loading; try again in a moment")
        }
        guard let isSaved = try await unlessAsked({ await file.save(isQuiet: true) }) else {
            return asked("The file changed on disk, so the app asks the user first.")
        }
        guard isSaved else {
            throw McpToolError("The file could not be saved; the app shows why")
        }
        return .object(["filePath": .string(tabPath), "saved": .bool(true)])
    }
}
