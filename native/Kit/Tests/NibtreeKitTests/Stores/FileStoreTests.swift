import Testing

@testable import NibtreeKit

/// Reading and saving the files behind the tabs, on a core and a disk that the test plays.
@MainActor
@Suite("Files in the editor", .timeLimit(.minutes(2)))
struct FileStoreTests {
    @Test("an edit marks the tab, Undo back to the disk's text takes the mark away, and a save writes")
    func edits() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        window.tabs.openFile("/w/a.ts")
        let text = try await window.text(of: "/w/a.ts")
        #expect(text.text == "one\ntwo\n")
        #expect(window.window.names == ["a*"])
        text.type("three")
        #expect(window.window.names == ["a!"])
        text.undo()
        #expect(window.window.names == ["a"])
        text.type("three")
        await window.texts.save()
        #expect(window.onDisk("a.ts") == "one\ntwo\nthree")
        #expect(window.window.names == ["a"])
        #expect(window.notes == ["Saved a.ts"])
        text.undo()
        #expect(window.window.names == ["a!"])
    }

    @Test("a save asked for while one writes writes the newest text; what is typed meanwhile stays unsaved")
    func savesInOrder() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        text.type("1")
        window.player.holdsAlso = ["write_worktree_file"]
        async let first = file.save(isQuiet: true)
        #expect(await eventually { !window.player.held.isEmpty })
        text.type("2")
        async let second = file.save(isQuiet: true)
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        #expect(await first)
        #expect(await second)
        #expect(window.onDisk("a.ts") == "one\ntwo\n12")
        #expect(!file.isDirty)

        text.type("3")
        window.player.holdsAlso = ["write_worktree_file"]
        async let third = file.save(isQuiet: true)
        #expect(await eventually { !window.player.held.isEmpty })
        text.type("4")
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        #expect(await third)
        #expect(window.onDisk("a.ts") == "one\ntwo\n123")
        #expect(file.isDirty)
        #expect(window.window.names == ["a!"])
    }

    @Test("a save that does not work says so, and the text stays unsaved")
    func failedSave() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        text.type("three")
        window.player.writeFailure = "Permission denied (os error 13)"
        await window.texts.save()
        #expect(window.player.notes.last?.title == "Save failed")
        #expect(window.player.notes.last?.detail == "Permission denied (os error 13)")
        #expect(window.window.names == ["a!"])
        #expect(window.onDisk("a.ts") == "one\ntwo\n")
        window.player.writeFailure = nil
        await window.texts.save()
        #expect(window.window.names == ["a"])
    }

    @Test("Windows line ends come back, and the clean-ups are one step to undo")
    func cleanUps() async throws {
        let window = try await TextsPlayer { $0.set(Preferences.trimTrailingWhitespace, to: true) }
        defer { window.stop() }
        window.player.disk["/w/c.ts"] = DiskText(text: "one\ntwo", eol: .crlf)
        let text = try await window.open("c.ts")
        text.type("  \nthree \t")
        window.player.holdsAlso = ["write_worktree_file"]
        async let saved: Void = window.texts.save()
        #expect(await eventually { !window.player.held.isEmpty })
        let call = window.player.held.removeFirst()
        #expect(window.player.argument("eol", of: call) == "crlf")
        #expect(window.player.argument("content", of: call) == "one\ntwo\nthree")
        window.player.answer(call)
        await saved
        text.undo()
        #expect(text.text == "one\ntwo  \nthree \t")
    }

    @Test("a change outside shows when nobody edited, and goes no further than what differs")
    func reload() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        text.caret = 6
        window.player.write("zero\none\ntwo\n", to: "/w/a.ts")
        try window.touch()
        #expect(await eventually { text.text == "zero\none\ntwo\n" })
        #expect(text.caret == 11)
        #expect(window.window.names == ["a"])
        // Another tab reads it once it shows.
        try await window.open("b.ts")
        window.player.write("new\n", to: "/w/a.ts")
        try window.touch()
        try await Task.sleep(for: .milliseconds(100))
        #expect(text.text == "zero\none\ntwo\n")
        window.tabs.activate("/w/a.ts", in: 0)
        #expect(await eventually { text.text == "new\n" })
    }

    @Test("a change outside never takes the place of edits, and a save asks before it writes over it")
    func conflict() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        text.type("mine")
        window.player.write("theirs\n", to: "/w/a.ts")
        try window.touch()
        #expect(await eventually { file.outside == .changed })
        #expect(text.text == "one\ntwo\nmine")
        async let kept = file.save()
        #expect(await window.answer(false)?.contains("was changed outside Nibtree") == true)
        #expect(await !kept)
        #expect(window.onDisk("a.ts") == "theirs\n")
        #expect(file.isDirty)
        async let written = file.save()
        await window.answer(true)
        #expect(await written)
        #expect(window.onDisk("a.ts") == "one\ntwo\nmine")
        #expect(file.outside == nil && !file.isDirty)
        // Without the watcher the save finds it by itself.
        text.type("!")
        window.player.write("again\n", to: "/w/a.ts")
        async let third = file.save()
        await window.answer(false)
        #expect(await !third)
        async let reverted: Void = file.revert()
        await window.answer(true)
        await reverted
        #expect(text.text == "again\n")
        #expect(file.outside == nil && !file.isDirty)
    }

    @Test("a file that was only touched, or got the same edits outside, is no conflict")
    func touched() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        text.type("mine")
        window.player.write("one\ntwo\n", to: "/w/a.ts")
        #expect(await file.save(isQuiet: true))
        text.type("more")
        window.player.write("one\ntwo\nminemore", to: "/w/a.ts")
        try window.touch()
        #expect(await eventually { !file.isDirty })
        #expect(file.outside == nil)
    }

    @Test("a file that is gone says so; with edits its text stays, and a save writes it again")
    func deleted() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        window.player.disk["/w/a.ts"] = nil
        try window.touch()
        #expect(await eventually { file.problem == FileStore.goneText })
        #expect(!file.isEditable)
        window.player.write("back\n", to: "/w/a.ts")
        try window.touch()
        #expect(await eventually { file.problem == nil && text.text == "back\n" })
        text.type("mine")
        window.player.disk["/w/a.ts"] = nil
        try window.touch()
        #expect(await eventually { file.outside == .deleted })
        #expect(file.problem == nil)
        #expect(await file.save(isQuiet: true))
        #expect(window.onDisk("a.ts") == "back\nmine")
        #expect(file.outside == nil)
    }

    @Test("a binary file has no text, and one that cannot be read says why")
    func unreadable() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        window.player.disk["/w/c.ts"] = DiskText(text: "0123", isBinary: true)
        window.tabs.openFile("/w/c.ts", pin: true)
        let file = try window.file("c.ts")
        #expect(await eventually { file.details != nil })
        #expect(file.details?.isBinary == true && file.details?.size == 4 && !file.isEditable)
        #expect(await !file.save())
        window.tabs.openFile("/w/d.ts", pin: true)
        let gone = try window.file("d.ts")
        #expect(await eventually { gone.problem == FileStore.goneText })
        window.tabs.openFile("/w/picture.png", pin: true)
        #expect(window.texts.file(at: "/w/picture.png") == nil)
    }

    @Test("a tab that closes while its file is written keeps nothing of it")
    func closesMeanwhile() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        text.type("three")
        window.player.holdsAlso = ["write_worktree_file"]
        async let saved = file.save(isQuiet: true)
        #expect(await eventually { !window.player.held.isEmpty })
        async let closed = window.tabs.close(["/w/a.ts"])
        await window.answer(true)
        #expect(await closed)
        window.player.answer(window.player.held.removeFirst())
        _ = await saved
        #expect(window.tabs.all.isEmpty)
        #expect(window.texts.file(at: "/w/a.ts") == nil)
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts.isEmpty)
    }
}
