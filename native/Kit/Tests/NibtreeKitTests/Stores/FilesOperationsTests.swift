import Testing

@testable import NibtreeKit

/// What the Files panel's operations ask, write and show, on a core that the test plays (`explorerOps.ts`).
@MainActor
@Suite("Files operations", .timeLimit(.minutes(2)))
struct FilesOperationsTests {
    private func message(_ question: WindowDialogs.Question?) -> String? {
        if case .confirm(let confirm)? = question?.kind {
            return confirm.message
        }
        return nil
    }

    @Test("a new file is created in the folder, shown, selected and opened; a cancelled one is not")
    func newFile() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        var opened: [String] = []
        panel.files.openFile = { path, pin in opened.append("\(path) \(pin)") }
        async let created: Void = panel.files.run(.newFile, on: panel.entries("/w/src/b.ts"))
        guard case .prompt(let prompt)? = await panel.question()?.kind else {
            Issue.record("No question")
            return
        }
        #expect(prompt.title == "New File")
        #expect(prompt.label == "In src")
        #expect(prompt.validate("B.ts") == "b.ts already exists in src")
        #expect(prompt.validate("neu é/x.ts") == nil)
        await panel.answer("neu é/x.ts")
        await created
        #expect(panel.player.fileCalls == ["create /w/src neu é/x.ts"])
        #expect(panel.rows.contains("/w/src/neu é/x.ts"))
        #expect(panel.selected == ["/w/src/neu é/x.ts"])
        #expect(opened == ["/w/src/neu é/x.ts true"])
        async let cancelled: Void = panel.files.run(.newFile, on: [])
        #expect(await panel.answer(nil)?.title == "New File")
        await cancelled
        #expect(panel.player.fileCalls.count == 1)
    }

    @Test("a new folder opens and is selected; a failure is told")
    func newFolder() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        async let created: Void = panel.files.run(.newFolder, on: panel.entries("/w/docs"))
        #expect(await panel.answer("neu")?.title == "New Folder")
        await created
        #expect(panel.selected == ["/w/docs/neu"])
        #expect(panel.files.expandedPaths.contains("/w/docs/neu"))
        panel.player.fileFailure = "Disk full"
        async let failed: Void = panel.files.run(.newFolder, on: [])
        await panel.answer("two")
        await failed
        #expect(panel.player.notes.last == WorkspaceNote(.error, "Could not create the folder", detail: "Disk full"))
    }

    @Test("a renamed folder stays open, and the opened file, the selection and a cut follow it")
    func rename() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.run(.cut, on: panel.entries("/w/src/lib/a.ts"))
        panel.files.follow(openedFile: "/w/src/lib/a.ts")
        async let renamed: Void = panel.files.run(.rename, on: panel.entries("/w/src"))
        guard case .prompt(let prompt)? = await panel.question()?.kind else {
            Issue.record("No question")
            return
        }
        #expect(prompt.title == "Rename Folder")
        #expect(prompt.initial == "src")
        #expect(prompt.selection == 0..<3)
        #expect(prompt.validate("Docs") == "docs already exists in w")
        await panel.answer("source")
        await renamed
        #expect(panel.player.fileCalls == ["rename /w/src source"])
        #expect(panel.rows.contains("/w/source/lib/a.ts") && !panel.rows.contains("/w/src"))
        #expect(panel.files.openedFile == "/w/source/lib/a.ts")
        #expect(panel.selected == ["/w/source/lib/a.ts"])
        #expect(panel.files.clipboard.paths == ["/w/source/lib/a.ts"])
        #expect(panel.files.clipboard.cutPaths == [PathKey("/w/source/lib/a.ts")])
        async let same: Void = panel.files.run(.rename, on: panel.entries("/w/README.md"))
        await panel.answer("README.md")
        await same
        #expect(panel.player.fileCalls.count == 1)
    }

    @Test("a drop asks before it moves, and a taken name is told without a question")
    func dropMoves() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        let docs = panel.entry("/w/docs")
        panel.player.clash = "b.ts"
        await panel.files.drop(["/w/src/b.ts"], on: docs, copies: false)
        #expect(panel.player.notes.last?.detail == "b.ts already exists in docs")
        panel.player.clash = nil
        async let cancelled: Void = panel.files.drop(["/w/src/b.ts"], on: docs, copies: false)
        let asked = await panel.answer(nil)
        await cancelled
        let question = "Move b.ts into docs?\n\nTurn this question off in Settings, Layout."
        #expect(message(asked) == question)
        #expect(!panel.player.fileCalls.contains { $0.hasPrefix("move") })
        // Two selected, one inside the other, count as one.
        async let moved: Void = panel.files.drop(["/w/src/lib", "/w/src/lib/a.ts"], on: docs, copies: false)
        await panel.answer("")
        await moved
        #expect(panel.player.fileCalls.last == "move /w/src/lib > /w/docs")
        #expect(panel.rows.contains("/w/docs/lib/a.ts"))
        #expect(panel.selected == ["/w/docs/lib"])
        panel.files.host.asksBeforeMoving = { false }
        await panel.files.drop(["/w/docs/lib"], on: nil, copies: false)
        #expect(panel.player.fileCalls.last == "move /w/docs/lib > /w")
    }

    @Test("a folder does not go into itself, and a drop where it is already does nothing")
    func refusedDrops() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.drop(["/w/src"], on: panel.entry("/w/src/lib"), copies: false)
        await panel.files.drop(["/w/src"], on: panel.entry("/w/src/lib"), copies: true)
        #expect(panel.titles == ["A folder cannot move into itself", "A folder cannot be copied into itself"])
        await panel.files.drop(["/w/src/b.ts"], on: panel.entry("/w/src"), copies: false)
        await panel.files.drop(["/w/no row"], on: panel.entry("/w/src"), copies: true)
        #expect(panel.player.fileCalls.isEmpty)
    }

    @Test("files from Finder are copied into the folder, or into the workspace folder")
    func finder() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.receive(["/elsewhere/ü.txt"], in: "/w/docs")
        await panel.files.receive(["/elsewhere/ü.txt"], in: nil)
        #expect(panel.player.fileCalls == ["copy_in /elsewhere/ü.txt > /w/docs", "copy_in /elsewhere/ü.txt > /w"])
        #expect(panel.selected == ["/w/copy of ü.txt"])
        let two = try await OpenFiles(["/w", "/v"])
        defer { two.player.stop() }
        await two.files.receive(["/elsewhere/ü.txt"], in: nil)
        #expect(two.player.fileCalls.isEmpty)
    }

    @Test("a cut moves once and is gone, a copy can be pasted again")
    func paste() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.run(.copy, on: panel.entries("/w/src/b.ts", "/w/src/lib"))
        #expect(panel.files.clipboard.cutPaths.isEmpty)
        await panel.files.run(.paste, on: panel.entries("/w/docs"))
        await panel.files.run(.paste, on: panel.entries("/w/README.md"))
        #expect(
            panel.player.fileCalls == ["copy /w/src/b.ts /w/src/lib > /w/docs", "copy /w/src/b.ts /w/src/lib > /w"])
        await panel.files.run(.cut, on: panel.entries("/w/src/b.ts"))
        await panel.files.run(.paste, on: panel.entries("/w/docs"))
        #expect(panel.player.fileCalls.last == "move /w/src/b.ts > /w/docs")
        #expect(panel.files.clipboard.mode == nil)
        let calls = panel.player.fileCalls.count
        await panel.files.run(.paste, on: panel.entries("/w/docs"))
        #expect(panel.player.fileCalls.count == calls)
    }

    @Test("duplicates each entry in its own folder; what was made before a failure is shown")
    func duplicate() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.run(.duplicate, on: panel.entries("/w/src/b.ts", "/w/README.md"))
        #expect(panel.player.fileCalls == ["copy /w/src/b.ts > /w/src", "copy /w/README.md > /w"])
        #expect(panel.selected == ["/w/src/copy of b.ts", "/w/copy of README.md"])
        panel.player.holdsAlso = ["file_copy"]
        async let failed: Void = panel.files.run(.duplicate, on: panel.entries("/w/src/b.ts", "/w/README.md"))
        #expect(await eventually { panel.player.held.count == 1 })
        panel.player.answer(panel.player.held[0])
        #expect(await eventually { panel.player.held.count == 2 })
        panel.player.fileFailure = "Disk full"
        panel.player.answer(panel.player.held[1])
        await failed
        #expect(panel.titles.last == "Could not duplicate")
        #expect(panel.selected == ["/w/src/copy of b.ts"])
    }

    @Test("the Trash asks, names what goes, and selects the next row")
    func trash() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.files.follow(openedFile: "/w/src/lib/a.ts")
        await panel.files.run(.copy, on: panel.entries("/w/src/lib/a.ts", "/w/README.md"))
        async let trashed: Void = panel.files.run(.trash, on: panel.entries("/w/src/lib", "/w/src/lib/a.ts"))
        let asked = await panel.answer("")
        await trashed
        #expect(
            message(asked) == "Move lib to the Trash? Everything inside goes too. You can put it back from the Trash.")
        #expect(panel.player.fileCalls == ["trash /w/src/lib"])
        #expect(!panel.rows.contains("/w/src/lib"))
        #expect(panel.selected == ["/w/src/b.ts"])
        #expect(panel.files.openedFile == nil)
        #expect(panel.files.clipboard.paths == ["/w/README.md"])
        async let two: Void = panel.files.run(.trash, on: panel.entries("/w/src/b.ts", "/w/README.md"))
        let both = await panel.answer(nil)
        await two
        #expect(
            message(both) == "Move 2 items to the Trash? b.ts, README.md. You can put it back from the Trash.")
        #expect(panel.player.fileCalls.count == 1)
    }
}
