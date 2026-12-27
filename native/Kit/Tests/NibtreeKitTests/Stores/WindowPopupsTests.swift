import Testing

@testable import NibtreeKit

@Suite("Popups of a window", .serialized)
@MainActor
struct WindowPopupsTests {
    private final class Ran {
        var commands: [CommandId] = []
        var hadKeyboard = false
    }

    private func start(_ folders: [String] = ["/w"]) async throws -> (window: TextsPlayer, popups: WindowPopups) {
        let window = try await TextsPlayer(folders)
        for name in ["c", "d", "e", "f"] {
            window.player.disk["/w/\(name).ts"] = DiskText(text: "one\n")
        }
        await window.texts.settings.load()
        let popups = WindowPopups(texts: window.texts)
        popups.menuInputs = { [weak window] in
            var inputs = MenuInputs()
            if let window {
                inputs.folderCount = window.tabs.workspace.folders.count
                inputs.read(window.tabs)
                inputs.read(window.texts)
            }
            return inputs
        }
        popups.has = { $0 != .gitPush }
        return (window, popups)
    }

    private func quickOpen(_ popups: WindowPopups) throws -> QuickOpen {
        guard case .quickOpen(let popup)? = popups.current else {
            throw SceneProblem("Quick Open is not open")
        }
        return popup
    }

    private func search(_ popups: WindowPopups) throws -> SearchEverywhere {
        guard case .searchEverywhere(let popup)? = popups.current else {
            throw SceneProblem("Search Everywhere is not open")
        }
        return popup
    }

    private func names(_ popup: QuickOpen) -> [String] {
        popup.list.entries.map { entry in
            if case .file(let file) = entry.row { file.name.text } else { entry.id }
        }
    }

    @Test("Go to File begins with the recent files, the one on the screen last, and then finds the others")
    func files() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        try await window.open("b.ts")
        #expect(await eventually { popups.recent.list.files.count == 2 })
        popups.openQuickOpen()
        let popup = try quickOpen(popups)
        #expect(names(popup) == ["a.ts", "b.ts"])
        #expect(popup.status == "Go to File")
        popup.typed = "ts:2"
        #expect(await eventually { names(popup).count == 6 })
        #expect(Set(popup.list.entries.compactMap(\.section)) == ["Recently opened", "File results"])
        #expect(popup.pick("f:/w/c.ts") == .file("/w/c.ts", at: TextPlace(line: 2)))
        popup.typed = "nothing"
        #expect(await eventually { popup.list.emptyText == "No files match" })
        #expect(popup.pick("f:/w/c.ts") == nil)
    }

    @Test("a prefix is another list, and help and Go to File write theirs")
    func modes() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        popups.openQuickOpen(">")
        let popup = try quickOpen(popups)
        #expect(popup.mode == .commands && popup.list.entries.count > 100)
        #expect(popup.pick("c:git.push") == nil)
        #expect(popup.pick("c:view.sidebar") == .command(.viewSidebar))
        #expect(popup.pick("c:edit.goToFile") == nil)
        #expect(popup.typed == "" && popup.mode == .files)
        popup.typed = "?"
        #expect(popup.pick("help:line") == nil)
        #expect(popup.typed == ":")
        #expect(popup.list.emptyText == "Current line: 1, column 1. Type a line number between 1 and 3.")
        popup.typed = ":2"
        #expect(popup.pick("line") == .place(TextPlace(line: 2)))
        popup.typed = ">zzzz"
        #expect(popup.list.emptyText == "No commands match")
    }

    @Test("the commands of the editor are on, as it had the keyboard, and run in it")
    func commands() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let pane = try #require(text.panes.first)
        text.keyboardGoesAway()
        popups.openQuickOpen(">")
        let popup = try quickOpen(popups)
        #expect(popup.pick("c:code.lineComment") == .command(.codeLineComment))
        popups.close()
        let ran = Ran()
        popups.run(.codeLineComment) { command in
            ran.commands.append(command)
            ran.hadKeyboard = pane.hasKeyboard
        }
        #expect(await eventually { ran.commands == [.codeLineComment] })
        #expect(ran.hadKeyboard)
        #expect(window.texts.settings.state.recentCommands == ["code.lineComment"])
        // Clear Recently Used is not one of them.
        popups.run(.commandsClearRecent) { ran.commands.append($0) }
        #expect(await eventually { ran.commands.count == 2 })
        #expect(window.texts.settings.state.recentCommands == ["code.lineComment"])
    }

    @Test("a line goes to the editor that the popup opened over")
    func line() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        popups.openQuickOpen(":")
        popups.close()
        popups.go(to: TextPlace(line: 2, column: 3))
        #expect(await eventually { text.panes.first?.place == EditorPlace(line: 2, column: 3) })
        #expect(await eventually { text.panes.first?.hasKeyboard == true })
    }

    @Test("one popup at a time, none over a dialog, and other folders close it")
    func alone() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        popups.isCovered = { true }
        popups.openQuickOpen()
        popups.openSearch()
        popups.openRecentFiles()
        #expect(popups.current == nil)
        popups.isCovered = { false }
        popups.openRecentFiles()
        popups.openQuickOpen()
        #expect(popups.current?.kind == "recentFiles")
        popups.close()
        popups.openSearch(.files)
        #expect(popups.current?.kind == "fileSearch")
        await window.tabs.workspace.open(folderPaths: ["/v"])
        #expect(await eventually { popups.current == nil })
        #expect(await eventually { window.player.search.calls == ["open", "close"] })
    }

    @Test("Search Everywhere: double Shift comes back to its last tab, the keys go to theirs")
    func tabs() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let pane = try #require(text.panes.first)
        pane.focus()
        pane.selectedText = "b.ts"
        popups.openSearch()
        var popup = try search(popups)
        #expect(popup.tab == .all && popup.query == "b.ts")
        #expect(await eventually { popup.rows.map(\.id) == ["h:Files", "f:/w/b.ts"] })
        popup.step(1)
        #expect(popup.tab == .files && popup.rows.map(\.id) == ["f:/w/b.ts"])
        #expect(popup.status == "1 file")
        popups.close()
        popups.openSearch()
        #expect(try search(popups).tab == .files)
        try search(popups).switchTo(.all)
        popups.close()
        popups.openSearch(.files)
        popup = try search(popups)
        popup.switchTo(.symbols)
        #expect(popup.tab == .files)
        popups.close()
        popups.openSearch()
        #expect(try search(popups).tab == .all)
    }

    @Test("a row for the others goes to its tab, a file opens at the line that is typed")
    func picks() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        popups.openSearch()
        let popup = try search(popups)
        #expect(popup.emptyText == "No recent files")
        popup.query = "c.ts:7:2"
        #expect(await eventually { popup.rows.count == 2 })
        let pick = popup.pick(popup.rows[1])
        #expect(pick?.path == "/w/c.ts" && pick?.place == TextPlace(line: 7, column: 2))
        #expect(popup.pick(.header("Files")) == nil)
        #expect(popup.pick(.more(.files, "3 more")) == nil)
        #expect(popup.tab == .files)
        popups.close()
        popups.open("/w/c.ts", at: TextPlace(line: 9), isPreview: true)
        #expect(await eventually { window.texts.editor(of: "/w/c.ts")?.place.line == 2 })
        #expect(window.window.names == ["c*"])
    }

    @Test("Recent Files: a file that is gone leaves the list, and one the core says nothing of opens")
    func gone() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        for name in ["c", "d", "e"] {
            try await window.open("\(name).ts")
        }
        #expect(await eventually { popups.recent.list.files.count == 3 })
        await window.tabs.close(["/w/c.ts", "/w/d.ts"])
        window.player.entries["/w"] = Samples.entries("e.ts")
        popups.openRecentFiles()
        guard case .recentFiles(let popup)? = popups.current else {
            Issue.record("Recent Files is not open")
            return
        }
        #expect(popup.start(popup.rows)?.path == "/w/d.ts")
        popups.close()
        popups.openRecent("/w/d.ts", toSide: false)
        #expect(await eventually { window.notes == ["File not found"] })
        #expect(popups.recent.list.paths == ["/w/e.ts", "/w/c.ts"])
        window.player.cannotLook = true
        popups.openRecent("/w/c.ts", toSide: false)
        #expect(await eventually { window.tabs.shown == "/w/c.ts" })
        #expect(popups.recent.list.files.count == 2)
    }

    @Test("Recent Files says when it is off")
    func off() async throws {
        let (window, popups) = try await start()
        defer { window.stop() }
        window.texts.settings.set(Preferences.recentFiles, to: false)
        popups.openRecentFiles()
        #expect(popups.current == nil)
        #expect(window.notes == ["Recent Files is off"])
    }
}
