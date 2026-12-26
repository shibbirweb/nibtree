import Foundation
import Testing

@testable import NibtreeKit

/// The Files panel's store over the real core.
@MainActor
@Suite("Files on the real core", .timeLimit(.minutes(5)))
struct RealFilesTests {
    private func open(_ folderPath: String) async throws -> FilesStore {
        let store = WorkspaceStore(
            client: try RealCore.client(), windowLabel: "files \(UUID().uuidString)", scanDelay: .milliseconds(200))
        await store.open(folderPath: folderPath)
        let files = FilesStore(workspace: store)
        files.show()
        #expect(await rest(files))
        return files
    }

    private func close(_ files: FilesStore) {
        files.hide()
        files.workspace.close()
        files.workspace.client.releaseWindow(files.workspace.windowLabel)
    }

    /// Waits for the folders that were asked for, not for a refresh after changes on disk: on Linux the core's watcher
    /// takes a `.gitignore` that is only read for a changed one, and each status reads it, so there they never end.
    private func rest(_ files: FilesStore) async -> Bool {
        try? await Task.sleep(for: .milliseconds(50))
        return await eventually { !files.isReading }
    }

    private func row(_ relativePath: String, _ files: FilesStore) throws -> TreeEntry {
        let path = WorkspacePaths.join(files.roots[0], relativePath)
        return try #require(files.shownEntries.first { WorkspacePaths.isSame($0.path, path) }, "\(relativePath)")
    }

    private func look(_ relativePath: String, _ files: FilesStore) throws -> FileRowLook {
        FileRowLook(try row(relativePath, files), changes: files.changes, openPath: nil)
    }

    private func openFolders(_ relativePaths: [String], _ files: FilesStore) async throws {
        for path in relativePaths {
            files.activate(try row(path, files))
            let isAtRest = await rest(files)
            let state = "\(files.unfinished ?? "at rest by now"), listing \(files.workspace.listingVersion)"
            #expect(isAtRest, "\(path): \(state)")
        }
    }

    @Test("list_directories has no field that Swift lacks, and an unchanged folder is not sent again")
    func replies() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newRepository(client)
        try FileManager.default.createDirectory(atPath: "\(folder)/ordner é", withIntermediateDirectories: true)
        try RealCore.write("*.log\n", to: "\(folder)/.gitignore")
        try RealCore.write("1", to: "\(folder)/a 日本.log")
        var check = ReplyCheck("list_directories")
        let arguments: CoreArguments = [
            "rootPath": folder, "dirPaths": ["", "ordner é", "gone"], "repoRoots": [folder],
            "known": [String: String](),
        ]
        let listings = try await check.run(client, arguments, as: [FolderListing].self)
        #expect(check.problems == [])
        #expect(listings.map(\.dirPath) == ["", "ordner é", "gone"])
        #expect(listings[0].entries.map(\.name) == ["ordner é", ".gitignore", "a 日本.log"])
        #expect(listings[0].entries.map(\.ignored) == [false, false, true])
        #expect(listings[1].entries.isEmpty && listings[1].error == nil)
        #expect(listings[2].error != nil)
        let again = try await client.listDirectories(
            rootPath: folder, dirPaths: [""], repoRoots: [folder], known: ["": listings[0].stamp])
        #expect(again.map(\.unchanged) == [true])
        let gone = await #expect(throws: CoreError.self) {
            try await client.listDirectories(rootPath: "\(folder)/gone", dirPaths: [""], repoRoots: [])
        }
        #expect(gone?.message == "Folder does not exist: \(folder)/gone")
    }

    @Test(
        "the messy demo: a repository in a repository has its own colors, and deleted files stay in their place",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func messyDemo() async throws {
        let files = try await open(try #require(RealCore.messyDemo))
        defer { close(files) }
        #expect(files.shownEntries.map(\.name).suffix(2) == ["states", "zz plain folder"])
        #expect(try look("apps", files).tone == .conflict)
        #expect(try look("libs", files).tone == nil)
        try await openFolders(
            [
                "apps", "apps/web", "apps/web/src", "apps/web/plain", "apps/web/plain/one", "apps/web/plain/one/two",
                "apps/web/plain/one/two/tool", "apps/web/packages", "apps/web/packages/ui",
            ], files)
        #expect(try look("apps/web/src/routes.ts", files).isDeleted)
        #expect(try look("apps/web/src/routes.ts", files).badge == "D")
        #expect(try look("apps/web/src/analytics.ts", files).badge == "A")
        #expect(try look("apps/web/plain/one/between.txt", files).badge == "U")
        #expect(try look("apps/web/plain/one/two/tool/tool.ts", files).badge == "M")
        #expect(try look("apps/web/packages/ui/button.ts", files).badge == "M")
        #expect(try look("apps/web/packages", files).hasDot)
        #expect(try look("apps/web/dist", files).isIgnored)
        let tool = try row("apps/web/plain/one/two/tool", files)
        #expect(tool.isRepo && !tool.ignored)
        #expect(files.branch(of: tool) == "main")

        let atlas = "projekte & ünïcode/atlas – 日本語 🌳 [v2.0]"
        try await openFolders(["projekte & ünïcode", atlas, "\(atlas)/docs", "\(atlas)/many"], files)
        #expect(try look("\(atlas)/docs/new name ü 文件.md", files).badge == "R")
        #expect(try look("\(atlas)/docs/becomes-a-link.md", files).badge == "T")
        #expect(try look("\(atlas)/docs/deleted-and-staged.md", files).isDeleted)
        #expect(try look("\(atlas)/ignored", files).isIgnored)
        #expect(try look("\(atlas)/many/folder-30", files).tone == nil)
        let gone = "\(files.roots[0])/\(atlas)/deep/level-01/level-02/level-03/none"
        files.host.tabs.openedFile = { gone }
        #expect(await files.findOpenedFile() == nil)
        #expect(try row("\(atlas)/deep/level-01/level-02/level-03/level-04", files).isDir)
    }

    @Test("links to folders: one to its own parent opens level by level, a broken one is a file")
    func links() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let manager = FileManager.default
        try manager.createDirectory(atPath: "\(folder)/real é", withIntermediateDirectories: true)
        try RealCore.write("1", to: "\(folder)/real é/a.txt")
        try manager.createSymbolicLink(atPath: "\(folder)/link", withDestinationPath: "real é")
        try manager.createSymbolicLink(atPath: "\(folder)/real é/up", withDestinationPath: "..")
        try manager.createSymbolicLink(atPath: "\(folder)/broken", withDestinationPath: "nowhere")
        let files = try await open(folder)
        defer { close(files) }
        #expect(files.shownEntries.map(\.name) == ["link", "real é", "broken"])
        try await openFolders(["link", "link/up", "link/up/link", "link/up/link/up"], files)
        // By its name: Foundation writes "é" as two characters on a Mac, which are other bytes.
        let deep = try row("link/up/link/up", files).path
        #expect(files.tree.children[PathKey(deep)]?.map(\.name) == ["link", "real é", "broken"])
        #expect(files.tree.children.count == 5)
        files.activate(try row("link", files))
        #expect(files.tree.children.count == 1)
    }

    @Test("3000 files in one folder, and more than 5000")
    func manyFiles() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        for number in 0..<3000 {
            try RealCore.write("", to: "\(folder)/\(number) é.txt")
        }
        let files = try await open(folder)
        #expect(files.shownEntries.count == 3000)
        close(files)
        for number in 3000..<5001 {
            try RealCore.write("", to: "\(folder)/\(number) é.txt")
        }
        let more = try await open(folder)
        defer { close(more) }
        #expect(more.shownEntries.count == 5000)
        #expect(more.tree.truncated == [PathKey(folder)])
    }

    #if os(Linux)
        @Test("two names that differ only in how é is written are two rows, each with its own color")
        func spellings() async throws {
            let client = try RealCore.client()
            let folder = try await RealCore.newRepository(client)
            let names = ["caf\u{E9}.txt", "cafe\u{301}.txt"]
            for name in names {
                try RealCore.write("1", to: "\(folder)/\(name)")
            }
            try await client.call("stage_files", ["repoPath": folder, "filePaths": [names[0]]])
            let files = try await open(folder)
            defer { close(files) }
            #expect(files.shownEntries.count == 2)
            #expect(try look(names[0], files).badge == "A")
            #expect(try look(names[1], files).badge == "U")
        }
    #endif

    @Test("a file written meanwhile shows by itself")
    func followsDisk() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newRepository(client)
        let files = try await open(folder)
        defer { close(files) }
        #expect(files.shownEntries.isEmpty)
        #expect(files.emptyWords == "This folder is empty.")
        // Again and again: a watcher may miss what happens right after its start.
        for number in 0..<40 where files.shownEntries.isEmpty {
            try RealCore.write("1", to: "\(folder)/neu 日本 \(number).txt")
            _ = await eventually(within: .seconds(1)) { !files.shownEntries.isEmpty }
        }
        #expect(files.shownEntries.first?.name.hasPrefix("neu 日本") == true)
    }
}
