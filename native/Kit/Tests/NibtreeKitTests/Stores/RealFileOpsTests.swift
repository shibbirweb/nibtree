import Foundation
import Testing

@testable import NibtreeKit

/// The file operations on the real core. Everything is written in folders that the tests make, never in the messy demo
/// itself, which other tests count.
@MainActor
@Suite("File operations on the real core", .timeLimit(.minutes(5)))
struct RealFileOpsTests {
    private func open(_ folderPath: String) async throws -> FilesStore {
        let store = WorkspaceStore(
            client: try RealCore.client(), windowLabel: "file ops \(UUID().uuidString)",
            scanDelay: .milliseconds(200))
        await store.open(folderPath: folderPath)
        let files = FilesStore(workspace: store)
        files.host.asksBeforeMoving = { false }
        files.show()
        #expect(await rest(files))
        return files
    }

    private func close(_ files: FilesStore) {
        files.hide()
        files.workspace.close()
        files.workspace.client.releaseWindow(files.workspace.windowLabel)
    }

    private func rest(_ files: FilesStore) async -> Bool {
        try? await Task.sleep(for: .milliseconds(50))
        return await eventually { !files.isReading }
    }

    /// Opens the folders down to an entry and gives its row.
    private func row(_ relativePath: String, _ files: FilesStore) async throws -> TreeEntry {
        let path = WorkspacePaths.join(files.roots[0], relativePath)
        let folders = FoldersToOpen.folders(from: files.roots[0], to: path)
        files.change { $0.open(folders) }
        await files.load(folders)
        // By its name: Foundation may write "é" as two characters on a Mac, which are other bytes.
        return try #require(files.shownEntries.first { $0.path == path }, "\(relativePath)")
    }

    /// Runs an operation and answers its question: a text to type, or "" for yes.
    private func run(
        _ op: FileOp, on targets: [TreeEntry], _ files: FilesStore, answer text: String? = nil
    ) async throws {
        let dialogs = WindowDialogs()
        files.host.dialogs = dialogs
        let running = Task { await files.run(op, on: targets) }
        if let text {
            #expect(await eventually { dialogs.active != nil })
            let question = try #require(dialogs.active)
            dialogs.answer(question.id, with: text.isEmpty ? .confirmed : .typed(PromptAnswer(text: text)))
        }
        await running.value
    }

    private func exists(_ relativePath: String, _ files: FilesStore) -> Bool {
        FileManager.default.fileExists(atPath: WorkspacePaths.join(files.roots[0], relativePath))
    }

    private func selected(_ files: FilesStore) -> [String] {
        files.selectedEntries.map(\.name)
    }

    @Test("each command answers as the types say, and a name that is taken is found before the move")
    func commands() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let roots = [folder]
        let created = try await client.fileCreate(
            workspaceRoots: roots, parentDir: folder, name: "a 日本/b.ts", isDir: false)
        #expect(created == "\(folder)/a 日本/b.ts")
        let other = try await client.fileCreate(workspaceRoots: roots, parentDir: folder, name: "other", isDir: true)
        var check = ReplyCheck("file_move")
        let arguments: CoreArguments = [
            "workspaceRoots": roots, "sourcePaths": [created], "targetDir": other, "dryRun": false,
        ]
        #expect(
            try await client.fileMoveClash(workspaceRoots: roots, sourcePaths: [created], targetDir: other) == nil)
        let moves = try await check.run(client, arguments, as: [WorkspacePaths.Move].self)
        #expect(check.problems == [])
        #expect(moves == [WorkspacePaths.Move(from: created, to: "\(other)/b.ts")])
        let copies = try await client.fileCopy(
            workspaceRoots: roots, sourcePaths: ["\(other)/b.ts"], targetDir: other)
        #expect(copies == ["\(other)/b copy.ts"])
        let renamed = try await client.fileRename(
            workspaceRoots: roots, entryPath: copies[0], newName: "B 2.ts")
        #expect(renamed == "\(other)/B 2.ts")
        _ = try await client.fileCreate(workspaceRoots: roots, parentDir: folder, name: "b.ts", isDir: false)
        let clash = try await client.fileMoveClash(
            workspaceRoots: roots, sourcePaths: ["\(other)/b.ts"], targetDir: folder)
        #expect(clash == "b.ts")
        let refused = await #expect(throws: CoreError.self) {
            try await client.fileMove(workspaceRoots: roots, sourcePaths: ["\(other)/b.ts"], targetDir: folder)
        }
        #expect(refused?.message.contains("b.ts already exists") == true)
        await #expect(throws: CoreError.self) {
            try await client.fileRename(workspaceRoots: roots, entryPath: folder, newName: "x")
        }
    }

    @Test(
        "each operation on a copy of the messy demo",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func messyDemo() async throws {
        let demo = URL(fileURLWithPath: try #require(RealCore.messyDemo))
        let copy = RealCore.home.appendingPathComponent("copy ü \(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: RealCore.home, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: demo, to: copy)
        defer { try? FileManager.default.removeItem(at: copy) }
        let files = try await open(copy.path)
        defer { close(files) }
        let atlas = "projekte & ünïcode/atlas – 日本語 🌳 [v2.0]"

        try await run(.newFile, on: [try await row("apps/web/src", files)], files, answer: "neu é/日本.ts")
        #expect(exists("apps/web/src/neu é/日本.ts", files))
        #expect(selected(files) == ["日本.ts"])
        // A repository inside another one is renamed, and stays one.
        try await run(.rename, on: [try await row("apps/web/packages/ui", files)], files, answer: "UI kit")
        #expect(exists("apps/web/packages/UI kit/.git", files))
        #expect(try await row("apps/web/packages/UI kit/button.ts", files).name == "button.ts")

        let emoji = try await row("\(atlas)/🎉 emoji 👩‍👩‍👧 name.txt", files)
        try await run(.duplicate, on: [emoji], files)
        #expect(selected(files) == ["🎉 emoji 👩‍👩‍👧 name copy.txt"])
        // Two that are selected, one inside the other.
        let nested = [
            try await row("\(atlas)/with spaces", files),
            try await row("\(atlas)/with spaces/it's \"quoted\" & more; $HOME #1 100%.txt", files),
        ]
        try await run(.cut, on: nested, files)
        try await run(.paste, on: [try await row("\(atlas)/docs", files)], files)
        #expect(exists("\(atlas)/docs/with spaces/it's \"quoted\" & more; $HOME #1 100%.txt", files))
        #expect(!exists("\(atlas)/with spaces", files))
        #expect(files.clipboard.mode == nil)
        // Into itself, and onto a name that is there.
        await files.move(["\(files.roots[0])/\(atlas)/docs"], into: "\(files.roots[0])/\(atlas)/docs", asks: false)
        let before = files.workspace.session
        try RealCore.write("1", to: "\(files.roots[0])/\(atlas)/docs/LICENSE")
        let isMoved = await files.move(
            ["\(files.roots[0])/\(atlas)/LICENSE"], into: "\(files.roots[0])/\(atlas)/docs", asks: false)
        #expect(!isMoved && exists("\(atlas)/LICENSE", files))
        #expect(files.workspace.session == before)

        // A folder with a file that was dropped from outside of the workspace.
        let outside = RealCore.home.appendingPathComponent("outside \(UUID().uuidString).txt")
        try RealCore.write("1", to: outside.path)
        await files.receive([outside.path], in: "\(files.roots[0])/\(atlas)/docs")
        #expect(exists("\(atlas)/docs/\(outside.lastPathComponent)", files))
        #expect(FileManager.default.fileExists(atPath: outside.path))
    }

    /// The only test that uses the real Trash: one file with a name of its own, which is taken out again.
    @Test("a file goes to the Trash")
    func trash() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let name = "nibtree-test-\(UUID().uuidString).txt"
        try RealCore.write("1", to: "\(folder)/\(name)")
        try RealCore.write("1", to: "\(folder)/kept.txt")
        let files = try await open(folder)
        defer { close(files) }
        try await run(.trash, on: [try await row(name, files)], files, answer: "")
        #expect(!exists(name, files))
        #expect(files.shownEntries.map(\.name) == ["kept.txt"])
        for path in Self.trashed(name) {
            try? FileManager.default.removeItem(atPath: path)
        }
    }

    private static func trashed(_ name: String) -> [String] {
        #if os(macOS)
            let trash = try? FileManager.default.url(
                for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            return [trash?.appendingPathComponent(name).path].compactMap { $0 }
        #else
            let trash = RealCore.home.appendingPathComponent(".local/share/Trash", isDirectory: true)
            return [
                trash.appendingPathComponent("files/\(name)").path,
                trash.appendingPathComponent("info/\(name).trashinfo").path,
            ]
        #endif
    }

    #if os(macOS)
        /// Foundation writes "é" as two characters, as Finder does; git tells it as one.
        @Test("a file with an accent as Finder writes it has its color, untracked and staged")
        func finderNames() async throws {
            let client = try RealCore.client()
            let folder = try await RealCore.newRepository(client)
            let decomposed = "cafe\u{301}.txt"
            try RealCore.write("1", to: "\(folder)/\(decomposed)")
            let files = try await open(folder)
            defer { close(files) }
            let look = { () -> FileRowLook? in
                files.shownEntries.first.map { FileRowLook($0, changes: files.changes, openPath: nil) }
            }
            #expect(look()?.badge == "U")
            try await client.call("stage_files", ["repoPath": folder, "filePaths": ["caf\u{E9}.txt"]])
            await files.workspace.refresh()
            #expect(look()?.badge == "A")
        }
    #endif
}
