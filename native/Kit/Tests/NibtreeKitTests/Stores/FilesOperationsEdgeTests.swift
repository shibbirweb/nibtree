import Testing

@testable import NibtreeKit

/// What may come between: a second press, a window that closes, edits that are not saved, and the watcher.
@MainActor
@Suite("Files operations, edge cases", .timeLimit(.minutes(2)))
struct FilesOperationsEdgeTests {
    @Test("the same operation does not run twice at once")
    func twice() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        await panel.files.run(.copy, on: panel.entries("/w/src/b.ts"))
        panel.player.holdsAlso = ["file_copy"]
        async let first: Void = panel.files.run(.paste, on: panel.entries("/w/docs"))
        #expect(await eventually { panel.player.held.count == 1 })
        await panel.files.run(.paste, on: panel.entries("/w/docs"))
        #expect(panel.player.held.count == 1)
        panel.player.answer(panel.player.held[0])
        await first
        #expect(panel.player.fileCalls.count == 1)
        async let asked: Void = panel.files.run(.trash, on: panel.entries("/w/README.md"))
        _ = await panel.question()
        await panel.files.run(.trash, on: panel.entries("/w/README.md"))
        // A key under the question does nothing either.
        #expect(!panel.files.press(FileKey(.delete)))
        await panel.answer(nil)
        await asked
        #expect(panel.dialogs.active == nil)
    }

    @Test("nothing is written once the folder or the window closed under a question")
    func closedMeanwhile() async throws {
        let panel = try await OpenFiles(["/w", "/v"])
        defer { panel.player.stop() }
        async let trashed: Void = panel.files.run(.trash, on: panel.entries("/v/v.txt"))
        _ = await panel.question()
        await panel.player.store.removeFolder(root: "/v")
        await panel.answer("")
        await trashed
        async let created: Void = panel.files.run(.newFile, on: panel.entries("/w/docs"))
        _ = await panel.question()
        panel.player.store.closeWorkspace()
        await panel.answer("x.ts")
        await created
        #expect(panel.player.fileCalls.isEmpty)
        let other = try await OpenFiles()
        defer { other.player.stop() }
        async let moved: Void = other.files.drop(["/w/README.md"], on: other.entry("/w/docs"), copies: false)
        _ = await other.question()
        other.dialogs.close()
        await moved
        #expect(other.player.fileCalls == ["try /w/README.md > /w/docs"])
    }

    @Test("a file with edits that are not saved is neither renamed, moved nor put into the Trash")
    func unsaved() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.tabs.openFile("/w/src/b.ts", pin: true)
        panel.tabs.setDirty("/w/src/b.ts", true)
        await panel.files.run(.trash, on: panel.entries("/w/src"))
        await panel.files.run(.rename, on: panel.entries("/w/src/b.ts"))
        panel.tabs.openFile("/w/src/lib/a.ts")
        panel.tabs.setDirty("/w/src/lib/a.ts", true)
        await panel.files.drop(["/w/src"], on: panel.entry("/w/docs"), copies: false)
        #expect(
            panel.player.notes == [
                WorkspaceNote(.info, "Save or revert b.ts first", detail: "It has unsaved changes."),
                WorkspaceNote(.info, "Save or revert b.ts first", detail: "It has unsaved changes."),
                WorkspaceNote(.info, "Save or revert 2 files first", detail: "b.ts, a.ts"),
            ])
        #expect(panel.player.fileCalls.isEmpty)
        #expect(panel.tabs.all.count == 2)
    }

    @Test("a write that the watcher does not tell of is read after a while, once, and one that it tells of is not")
    func afterWrite() async throws {
        let panel = try await OpenFiles(delay: .milliseconds(600))
        defer { panel.player.stop() }
        let reads = { panel.player.commands.filter { $0 == "get_status" }.count }
        let (before, listing) = (reads(), panel.player.store.listingVersion)
        panel.player.store.filesWritten(["/w/README.md"])
        try await Task.sleep(for: .milliseconds(200))
        #expect(reads() == before)
        #expect(await eventually { reads() == before + 1 })
        #expect(panel.player.store.listingVersion == listing + 1)
        panel.player.store.filesWritten(["/w/README.md"])
        try panel.player.repoChanged(Samples.repo("/w"))
        #expect(await eventually { reads() == before + 2 })
        try await Task.sleep(for: .milliseconds(1000))
        #expect(reads() == before + 2)
        #expect(panel.player.store.listingVersion == listing + 1)
    }

    @Test("keys: Paste and Rename take the row with the keyboard, Escape only drops a cut")
    func keys() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.files.selectOnly("/w/src/b.ts")
        #expect(!panel.files.press(FileKey(.escape)))
        #expect(panel.files.press(FileKey(.letter("x"), command: true)))
        #expect(await eventually { panel.files.clipboard.mode == .cut })
        #expect(panel.files.press(FileKey(.escape)))
        #expect(panel.files.clipboard.mode == nil)
        #expect(!panel.files.press(FileKey(.letter("a"), command: true)))
        #expect(panel.files.press(FileKey(.letter("c"), command: true)))
        #expect(await eventually { panel.files.clipboard.mode == .copy })
        panel.files.selectOnly("/w/docs")
        #expect(panel.files.press(FileKey(.letter("v"), command: true)))
        #expect(await eventually { panel.player.fileCalls == ["copy /w/src/b.ts > /w/docs"] })
    }

    @Test("a right click on one of several rows is for all of them, on another row for that one")
    func menuTargets() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.files.select(["/w/src/b.ts", "/w/README.md"])
        #expect(panel.files.openMenu(on: panel.entry("/w/README.md"), splitEditor: true).targets.count == 2)
        #expect(panel.selected.count == 2)
        let docs = panel.files.openMenu(on: panel.entry("/w/docs"), splitEditor: true)
        #expect(docs.targets.map(\.path) == ["/w/docs"])
        #expect(panel.selected == ["/w/docs"])
        #expect(panel.files.openMenuBelowRows()?.targets.map(\.path) == ["/w"])
        #expect(panel.selected.isEmpty)
        var copied: [String] = []
        panel.files.host.copyText = { text in
            copied.append(text)
            return true
        }
        #expect(await panel.files.perform(.copyRelativePath, on: panel.entries("/w/src/b.ts")))
        #expect(await panel.files.perform(.run(.copyPaths), on: panel.entries("/w/src/b.ts", "/w/docs")))
        #expect(copied == ["src/b.ts", "/w/src/b.ts\n/w/docs"])
        #expect(panel.titles == ["Copied to clipboard", "Copied to clipboard"])
        #expect(await !panel.files.perform(.reveal, on: panel.entries("/w/docs")))
    }

    @Test("3000 rows are cut, moved and forgotten without a long wait")
    func manyRows() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.player.entries["/w/src"] = (0..<3000).map {
            DirEntry(name: "file é \($0).txt", isDir: false, ignored: false, isRepo: false)
        }
        await panel.files.refresh()
        let rows = panel.files.shownEntries.filter { $0.name.hasPrefix("file") }
        #expect(rows.count == 3000)
        let began = ContinuousClock.now
        await panel.files.run(.cut, on: rows)
        #expect(panel.files.clipboard.cutPaths.count == 3000)
        let moves = rows.map { WorkspacePaths.Move(from: $0.path, to: "/w/docs/\($0.name)") }
        panel.files.select(rows.map(\.path))
        _ = panel.files.follow(moves)
        #expect(panel.files.clipboard.cutPaths.contains(PathKey("/w/docs/file é 7.txt")))
        panel.files.forget(moves.map(\.to))
        #expect(panel.files.clipboard.paths.isEmpty)
        // Generous, for a busy machine: comparing each pair takes far longer.
        #expect(ContinuousClock.now - began < .seconds(10))
    }
}
