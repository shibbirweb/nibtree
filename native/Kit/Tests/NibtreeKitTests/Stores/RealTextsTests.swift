import Foundation
import Testing

@testable import NibtreeKit

/// Opening, editing and saving on the real core and disk. Files are written only in folders that the tests make.
@MainActor
@Suite("Texts on the real core", .timeLimit(.minutes(5)))
struct RealTextsTests {
    @MainActor
    private struct Window {
        let store: WorkspaceStore
        let tabs: TabsStore
        let texts: FilesInEditor
        let dialogs = WindowDialogs()
        let notes: Notes

        var root: String { store.folders[0].root }

        func close() {
            store.close()
            store.client.releaseWindow(store.windowLabel)
        }

        /// Opens a file and gives it once it was read.
        func open(_ name: String) async throws -> FileStore {
            let path = WorkspacePaths.join(root, name)
            tabs.openFile(path, pin: true)
            let file = try #require(texts.file(at: path))
            #expect(await eventually { file.details != nil || file.problem != nil })
            return file
        }
    }

    @MainActor
    private final class Notes {
        var titles: [String] = []
    }

    private func open(_ folderPath: String) async throws -> Window {
        let store = WorkspaceStore(
            client: try RealCore.client(), windowLabel: "texts \(UUID().uuidString)", scanDelay: .milliseconds(200))
        let tabs = TabsStore(
            workspace: store, settings: SettingsStore(client: store.client, windowLabel: store.windowLabel))
        let window = Window(
            store: store, tabs: tabs, texts: FilesInEditor(tabs: tabs, makeText: PlainText.make), notes: Notes())
        window.texts.connect(dialogs: window.dialogs) { _, _ in nil }
        store.onNote = { [notes = window.notes] in notes.titles.append($0.title) }
        await store.open(folderPath: folderPath)
        _ = await eventually { !tabs.isRestoring }
        return window
    }

    private func newWindow(_ files: [String: String]) async throws -> Window {
        let folder = try await RealCore.newRepository(try RealCore.client())
        for (name, text) in files {
            try RealCore.write(text, to: "\(folder)/\(name)")
        }
        return try await open(folder)
    }

    private func bytes(_ name: String, _ window: Window) throws -> [UInt8] {
        Array(try Data(contentsOf: URL(fileURLWithPath: WorkspacePaths.join(window.root, name))))
    }

    private func type(_ words: String, into file: FileStore) throws {
        let text = try #require(file.editor.text as? PlainText)
        text.type(words)
    }

    @Test("each command answers as the types say")
    func commands() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        try RealCore.write("one\r\ntwo", to: "\(folder)/a.txt")
        var reading = ReplyCheck("read_worktree_file")
        let file = try await reading.run(
            client, ["repoPath": folder, "filePath": "a.txt", "knownVersion": nil], as: FileContent.self)
        #expect(reading.problems == [])
        #expect(file.content == "one\ntwo" && file.eol == .crlf && file.size == 8 && !file.binary && !file.unchanged)
        let same = try await client.readWorktreeFile(repoPath: folder, filePath: "a.txt", knownVersion: file.version)
        #expect(same.unchanged && same.version == file.version && same.content.isEmpty)
        let version = try await client.writeWorktreeFile(
            repoPath: folder, filePath: "a.txt", content: "1\n2", eol: .crlf)
        #expect(version != file.version)
        #expect(
            try await client.readWorktreeFile(repoPath: folder, filePath: "a.txt", knownVersion: version).unchanged)
        try await client.watchOpenFiles(["\(folder)/a.txt"], window: "texts")

        let tabPath = "\(folder)/a.txt"
        #expect(try await client.unsavedRead(tabPath: tabPath) == nil)
        try await client.unsavedWrite(tabPath: tabPath, workspaceId: folder, base: "4-abc", text: "\u{FEFF}é\n🌳")
        var listing = ReplyCheck("unsaved_list")
        let listed = try await listing.run(client, [:], as: [UnsavedMeta].self)
        #expect(listing.problems == [])
        #expect(listed.contains { $0.tabPath == tabPath && $0.workspaceId == folder })
        var kept = ReplyCheck("unsaved_read")
        let text = try await kept.run(client, ["tabPath": tabPath], as: UnsavedText.self)
        #expect(kept.problems == [])
        #expect(text.text == "\u{FEFF}é\n🌳" && text.base == "4-abc")
        try await client.unsavedRemove(tabPaths: [tabPath])
        #expect(try await client.unsavedRead(tabPath: tabPath) == nil)
    }

    @Test("Windows line ends, a missing last line break and a byte order mark stay as they are")
    func bytesStay() async throws {
        let window = try await newWindow(["a.txt": "\u{FEFF}one\r\ntwo", "mixed.txt": "1\r\n2\r\n3\n"])
        defer { window.close() }
        let file = try await window.open("a.txt")
        #expect(file.details?.eol == .crlf)
        try type(" 2", into: file)
        #expect(await file.save())
        #expect(try bytes("a.txt", window) == Array("\u{FEFF}one\r\ntwo 2".utf8))
        // Both kinds: the one with more lines wins, as in the current app.
        let mixed = try await window.open("mixed.txt")
        #expect(!mixed.isDirty)
        try type("4", into: mixed)
        #expect(await mixed.save())
        #expect(try bytes("mixed.txt", window) == Array("1\r\n2\r\n3\r\n4".utf8))
    }

    @Test("a file without write permission keeps its text unsaved")
    func readOnly() async throws {
        let window = try await newWindow(["a.txt": "one\n"])
        defer { window.close() }
        let path = "\(window.root)/a.txt"
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: path)
        guard !FileManager.default.isWritableFile(atPath: path) else {
            // Whoever runs this may write everything.
            return
        }
        let file = try await window.open("a.txt")
        try type("two", into: file)
        #expect(await !file.save())
        #expect(window.notes.titles == ["Save failed"])
        #expect(file.isDirty)
        #expect(try bytes("a.txt", window) == Array("one\n".utf8))
    }

    @Test("a file deleted while it is open is written again by a save")
    func deleted() async throws {
        let window = try await newWindow(["a.txt": "one\n"])
        defer { window.close() }
        let file = try await window.open("a.txt")
        try type("two", into: file)
        try FileManager.default.removeItem(atPath: "\(window.root)/a.txt")
        #expect(await eventually { file.outside == .deleted })
        #expect(await file.save())
        #expect(try bytes("a.txt", window) == Array("one\ntwo".utf8))
        #expect(file.outside == nil && !file.isDirty)
    }

    @Test("names with an accent in either spelling are the files they say")
    func accents() async throws {
        let window = try await newWindow(["cafe\u{301} 日本 🌳.txt": "one\n"])
        defer { window.close() }
        // As the disk has it, which the Files panel shows.
        let name = try #require(
            try await window.store.client.listDirectories(rootPath: window.root, dirPaths: [""], repoRoots: [])
                .first?.entries.first?.name)
        let file = try await window.open(name)
        #expect(file.problem == nil)
        try type("two", into: file)
        #expect(await file.save())
        #expect(try bytes(name, window) == Array("one\ntwo".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: window.root).count == 2)
    }

    @Test("a write outside shows by itself, and one between two saves asks")
    func outside() async throws {
        let window = try await newWindow(["a.txt": "one\n"])
        defer { window.close() }
        let file = try await window.open("a.txt")
        let text = try #require(file.editor.text as? PlainText)
        try RealCore.write("one\ntwo\n", to: "\(window.root)/a.txt")
        #expect(await eventually { text.text == "one\ntwo\n" })
        text.type("mine\n")
        #expect(await file.save())
        text.type("more\n")
        try RealCore.write("theirs and longer\n", to: "\(window.root)/a.txt")
        async let saved = file.save()
        #expect(await eventually { window.dialogs.active != nil })
        window.dialogs.answer(try #require(window.dialogs.active).id, with: nil)
        #expect(await !saved)
        #expect(try bytes("a.txt", window) == Array("theirs and longer\n".utf8))
        #expect(file.isDirty)
    }

    @Test("a text survives its window, and is there unsaved in the next one")
    func nextWindow() async throws {
        let first = try await newWindow(["a.txt": "one\n"])
        try type("two é 🌳", into: try await first.open("a.txt"))
        let untitled = try #require(first.tabs.newUntitled())
        #expect(await eventually { first.texts.editor(of: untitled)?.text != nil })
        (first.texts.editor(of: untitled)?.text as? PlainText)?.type("Notes")
        let root = first.root
        #expect(await first.texts.mayLeave("Close the window"))
        first.close()
        let second = try await open(root)
        defer { second.close() }
        #expect(second.tabs.all.count == 2)
        #expect(second.tabs.all.allSatisfy { $0.isDirty })
        let file = try await second.open("a.txt")
        #expect(file.isDirty)
        #expect(file.editor.text?.text == "one\ntwo é 🌳")
        #expect(file.outside == nil)
        #expect(await file.save())
        second.tabs.activate(untitled, in: 0)
        #expect(await eventually { second.texts.editor(of: untitled)?.text?.text == "Notes" })
        await second.tabs.throwAway(untitled)
        await second.texts.unsaved.flush()
        let left = try await second.store.client.unsavedList().filter { $0.workspaceId == root }
        #expect(left.isEmpty)
    }

    @Test("a pull while no window is open is asked about at the next start")
    func pulledMeanwhile() async throws {
        let first = try await newWindow(["a.txt": "one\n"])
        try type("mine", into: try await first.open("a.txt"))
        let root = first.root
        #expect(await first.texts.mayLeave("Close the window"))
        first.close()
        try RealCore.write("pulled\n", to: "\(root)/a.txt")
        let second = try await open(root)
        defer { second.close() }
        let file = try await second.open("a.txt")
        #expect(await eventually { file.outside == .changed })
        async let saved = file.save()
        #expect(await eventually { second.dialogs.active != nil })
        second.dialogs.answer(try #require(second.dialogs.active).id, with: nil)
        #expect(await !saved)
        #expect(try bytes("a.txt", second) == Array("pulled\n".utf8))
        await second.tabs.throwAway(file.path)
        await second.texts.unsaved.flush()
    }

    @Test(
        "the files of the messy demo open as they are",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func messyDemo() async throws {
        let demo = try #require(RealCore.messyDemo)
        let window = try await open("\(demo)/projekte & ünïcode/atlas – 日本語 🌳 [v2.0]")
        defer { window.close() }
        let long = try await window.open("src/four-thousand-lines.ts")
        #expect(long.editor.text?.text.utf8.filter { $0 == UInt8(ascii: "\n") }.count == 4001)
        #expect(try await window.open("assets/one-megabyte.txt").editor.text.map { $0.length >= 1_048_576 } == true)
        #expect(try await window.open("assets/data.bin").details?.isBinary == true)
        #expect(try await window.open("empty file.txt").editor.text?.text.isEmpty == true)
        #expect(try await window.open("docs/windows-lines.txt").details?.eol == .crlf)
        #expect(try await window.open("docs/no-newline.txt").editor.text?.text == "no newline at the end")
        #expect(try await window.open("文件夹/子 文件夹/日本語の名前.txt").editor.text?.text == "日本語\n")
        #expect(try await window.open("ignored/output.log").editor.text?.text == "ignored\n")
        #expect(try await window.open("docs/deleted.md").problem == FileStore.goneText)
        #expect(window.tabs.all.allSatisfy { !$0.isDirty })
        #expect(window.notes.titles.isEmpty)
    }
}

extension TabsStore {
    /// Closes a tab as if someone agreed to lose its text.
    fileprivate func throwAway(_ tabPath: String) async {
        setDirty(tabPath, false)
        await close([tabPath])
    }
}
