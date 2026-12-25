import Foundation
import Testing

@testable import NibtreeKit

/// Workspaces on the real core: the messy demo, and repositories made in the test's own folders.
@MainActor
@Suite("Workspaces on the real core", .timeLimit(.minutes(5)))
struct WorkspaceTests {
    private func makeStore() throws -> WorkspaceStore {
        WorkspaceStore(
            client: try RealCore.client(), windowLabel: "workspace \(UUID().uuidString)",
            scanDelay: .milliseconds(200))
    }

    private func close(_ store: WorkspaceStore) {
        store.close()
        store.client.releaseWindow(store.windowLabel)
    }

    @Test("a workspace file's fields, and git init's answer")
    func replies() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        var making = ReplyCheck("init_repository")
        let made = try await making.run(client, ["folderPath": folder], as: RepoInfo.self)
        #expect(making.problems == [])
        #expect(made.root == folder)
        let file = "\(folder)/w é.code-workspace"
        let text = """
            { // mine
            "folders": [{"path": "."}, {"path": "gone"}], "settings": {},}
            """
        try RealCore.write(text, to: file)
        var reading = ReplyCheck("read_workspace_file")
        let read = try await reading.run(client, ["filePath": file], as: WorkspaceFile.self)
        #expect(reading.problems == [])
        #expect(read == WorkspaceFile(name: "w é", folders: [folder], missing: ["gone"]))
        #expect(try await client.readWorkspaceFile(filePath: file) == read)
    }

    @Test(
        "two folders of the messy demo, a nested repository active, saved to a file and opened again",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func twoFolders() async throws {
        let store = try makeStore()
        defer { close(store) }
        var remembered: [String: String] = [:]
        store.rememberedRepository = { remembered[$0] }
        store.rememberRepository = { remembered[$0] = $1 }
        let demo = try #require(RealCore.messyDemo)
        await store.open(folderPath: "\(demo)/apps/web")
        await store.addFolder(folderPath: "\(demo)/projekte & ünïcode")
        #expect(store.problems.isEmpty)
        #expect(store.workspace?.name == "web, projekte & ünïcode")
        #expect(store.repositories.count == 6)
        for repo in store.repositories {
            let status = try #require(store.statuses[repo.root])
            let expected = try gitChangeCount(repo.root)
            #expect(status.files.count == expected, "\(repo.relativePath)")
        }
        let nested = try #require(store.repositories.first { $0.name == "ui" })
        await store.setActiveRepository(root: nested.root)
        #expect(store.activeStatus != nil)
        #expect(store.refs != nil)
        // A file of a nested repository is that one's, with the path git takes.
        let file = WorkspacePaths.locate("\(nested.root)/src/a é.ts", in: store.repositories)
        #expect(file == WorkspacePaths.Location(repository: nested, path: "src/a é.ts"))

        let folder = try await RealCore.newFolder(store.client)
        let target = "\(folder)/two é"
        #expect(await store.saveWorkspaceAs(filePath: target))
        let again = try makeStore()
        defer { close(again) }
        again.rememberedRepository = { remembered[$0] }
        #expect(await again.openWorkspaceFile(filePath: "\(target).nibtree-workspace"))
        #expect(again.problems.isEmpty)
        #expect(again.workspace == store.workspace)
        #expect(again.workspace?.name == "two é")
        #expect(again.repositories == store.repositories)
        #expect(again.activeRepository == nested)
    }

    @Test(
        "a folder that is only a subfolder of a repository",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func subfolder() async throws {
        let store = try makeStore()
        defer { close(store) }
        let demo = try #require(RealCore.messyDemo)
        await store.open(folderPath: "\(demo)/apps/web/src")
        #expect(store.repositories.map(\.name) == ["web"])
        #expect(store.repositories.map(\.relativePath) == [""])
        let workspace = try #require(store.workspace)
        #expect(HeaderMenus.showsRepositories(workspace, store.repositories))
        let expected = try gitChangeCount("\(demo)/apps/web")
        #expect(store.changeCount == expected)
    }

    @Test("a repository inside a folder that another one ignores")
    func ignoredFolder() async throws {
        let store = try makeStore()
        defer { close(store) }
        let outer = try await RealCore.newRepository(store.client)
        try RealCore.write("private/\n", to: "\(outer)/.gitignore")
        try runGit(["init", "-q", "\(outer)/private/inner é"])
        try RealCore.write("1", to: "\(outer)/private/inner é/a.txt")
        await store.open(folderPath: outer)
        #expect(store.repositories.count == 2)
        let inner = try #require(store.repositories.last)
        #expect(store.statuses[inner.root]?.files.map(\.path) == ["a.txt"])
        #expect(store.statuses[outer]?.files.map(\.path) == [".gitignore"])
    }

    @Test("Initialize Repository in a plain folder, and work that the core refuses")
    func initializes() async throws {
        let store = try makeStore()
        defer { close(store) }
        let folder = try await RealCore.newFolder(store.client)
        await store.open(folderPath: folder)
        #expect(store.activeRepository == nil)
        await store.initializeRepository(in: folder)
        #expect(store.activeRepository?.root == folder)
        #expect(store.activeStatus != nil)
        let client = store.client
        try RealCore.write("1", to: "\(folder)/a é.txt")
        await store.run("Staging", refresh: .status) { (repoPath: String) -> Void in
            try await client.call("stage_files", ["repoPath": repoPath, "filePaths": ["a é.txt"]])
        }
        #expect(store.problems.isEmpty)
        #expect(store.activeStatus?.files.map(\.staged) == [.added])
        await store.initializeRepository(in: "\(folder)/gone")
        #expect(store.problem?.title == "Could not initialize repository")
    }

    @Test("a folder with 50 repositories")
    func many() async throws {
        let store = try makeStore()
        defer { close(store) }
        let folder = try await RealCore.newFolder(store.client)
        for number in 0..<50 {
            let repoPath = "\(folder)/\(number)"
            try FileManager.default.createDirectory(atPath: repoPath, withIntermediateDirectories: true)
            _ = try await store.client.initRepository(folderPath: repoPath)
        }
        await store.open(folderPath: folder)
        #expect(store.repositories.count == 50)
        #expect(store.statuses.count == 50)
        #expect(store.problems.isEmpty)
    }
}
