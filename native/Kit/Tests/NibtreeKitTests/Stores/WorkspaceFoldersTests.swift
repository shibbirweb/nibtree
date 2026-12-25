import Foundation
import Testing

@testable import NibtreeKit

/// Several folders, workspace files and what comes late, over a core the test plays.
@MainActor
@Suite("Workspace folders", .timeLimit(.minutes(1)))
struct WorkspaceFoldersTests {
    private let web = Samples.repo("/a/web", relativePath: "web")
    private let api = Samples.repo("/a/api", relativePath: "api")
    private let tool = Samples.repo("/b/tool", relativePath: "tool")

    private func makePlayer() throws -> StorePlayer {
        let player = try StorePlayer(holds: false)
        player.folders = ["/a": [web, api], "/b": [tool], "/c": []]
        return player
    }

    @Test("opens several folders together, each once, and tells of the ones it leaves out")
    func opensSeveral() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        #expect(await player.store.open(folderPaths: ["/a", "/gone", "/b", "/a"]))
        #expect(player.store.folders.map(\.root) == ["/a", "/b"])
        #expect(player.store.folders.map(\.repositoryRoots) == [["/a/web", "/a/api"], ["/b/tool"]])
        #expect(player.store.repositories == [api, web, tool])
        #expect(player.store.workspace?.name == "a, b")
        #expect(player.store.problems.map(\.title) == ["Could not open gone"])
        #expect(player.store.statuses.count == 3)
        #expect(await player.store.open(folderPaths: ["/gone", "/gone too"]) == false)
        #expect(player.store.folders.count == 2)
        #expect(player.store.problems.map(\.title) == ["Could not open gone", "Could not open gone too"])
        // The next opening forgets them.
        #expect(await player.store.open(folderPath: "/c"))
        #expect(player.store.problems.isEmpty)
    }

    @Test("says which folder it looks at while they open")
    func card() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        player.holdsAlso = ["open_workspace"]
        let store = player.store
        let opening = Task { await store.open(folderPaths: ["/a", "/b"]) }
        #expect(await eventually { player.held.count == 1 })
        #expect(store.openingCard?.title == "Opening 2 folders")
        #expect(store.openingCard?.step == "Looking for repositories in a...")
        player.answer(player.held.removeFirst())
        #expect(await eventually { player.held.count == 1 })
        #expect(store.openingCard?.step == "Looking for repositories in b...")
        player.answer(player.held.removeFirst())
        #expect(await opening.value)
        #expect(store.openingCard == nil)
        let adding = Task { await store.addFolder(folderPath: "/c") }
        #expect(await eventually { player.held.count == 1 })
        #expect(store.openingCard == OpeningProgress.Card(title: "Adding c", step: "Looking for repositories..."))
        store.close()
        #expect(store.openingCard == nil)
        player.answer(player.held.removeFirst())
        await adding.value
        #expect(store.folders.isEmpty)
    }

    @Test("adds a folder, once, and takes it out again with its repositories")
    func addsAndRemoves() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let store = player.store
        await store.addFolder(folderPath: "/c")
        #expect(store.folders.map(\.root) == ["/c"])
        #expect(store.activeRepository == nil)
        await store.addFolder(folderPath: "/b")
        #expect(store.workspace?.id == "/c\n/b")
        #expect(store.activeRepository == tool)
        #expect(store.refs?.remotes == [tool.root])
        #expect(store.statuses.count == 1)
        await store.addFolder(folderPath: "/b")
        #expect(store.folders.count == 2)
        let titles = ["Added b to the workspace", "b is already in the workspace"]
        #expect(player.notes.map(\.title) == titles)
        await store.addFolder(folderPath: "/gone")
        #expect(store.problem?.title == "Could not add folder")
        await store.addFolder(folderPath: "/a")
        #expect(store.problem == nil)
        await store.setActiveRepository(root: web.root)

        await store.removeFolder(root: "/a")
        #expect(store.repositories == [tool])
        #expect(Array(store.statuses.keys) == [tool.root])
        #expect(store.activeRepository == tool)
        #expect(store.refs?.remotes == [tool.root])
        await store.removeFolder(root: "/nowhere")
        await store.removeFolder(root: "/c")
        await store.removeFolder(root: "/b")
        #expect(store.workspace == nil)
        #expect(player.commands.filter { $0 == "unwatch_workspace" }.count >= 2)
    }

    @Test("a repository around two folders stays while one of them does")
    func sharedRepository() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let around = Samples.repo("/big")
        player.folders = ["/big/one": [around], "/big/two": [around]]
        await player.store.open(folderPaths: ["/big/one", "/big/two"])
        #expect(player.store.repositories == [around])
        await player.store.removeFolder(root: "/big/one")
        #expect(player.store.repositories == [around])
        #expect(player.store.activeStatus != nil)
    }

    @Test("a folder added while a scan is on its way keeps its repositories")
    func addedMeanwhile() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let store = player.store
        await store.open(folderPath: "/a")
        player.holdsAlso = ["discover_repositories"]
        let scanning = Task { await store.refresh() }
        #expect(await eventually { player.held.count == 1 })
        await store.addFolder(folderPath: "/b")
        #expect(store.repositories.count == 3)
        player.holdsAlso = []
        player.answer(player.held.removeFirst())
        await scanning.value
        #expect(store.repositories == [api, web, tool])
        #expect(store.folders.map(\.repositoryRoots) == [["/a/web", "/a/api"], ["/b/tool"]])
    }

    @Test("an older scan never replaces a newer one")
    func scansOutOfOrder() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let store = player.store
        await store.open(folderPath: "/a")
        player.holdsAlso = ["discover_repositories"]
        let first = Task { await store.findRepositories() }
        #expect(await eventually { player.held.count == 1 })
        let second = Task { await store.findRepositories() }
        #expect(await eventually { player.held.count == 2 })
        let older = player.held.removeFirst()
        player.answer(player.held.removeFirst(), [web])
        #expect(await second.value)
        player.answer(older, [web, api])
        #expect(await first.value == false)
        #expect(store.repositories == [web])
    }

    @Test("says what a scan found by itself")
    func found() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        await player.store.open(folderPath: "/b")
        player.folders["/b"] = [tool, Samples.repo("/b/new", relativePath: "new")]
        try player.workspaceChanged("/b")
        #expect(await eventually { player.notes.map(\.title) == ["Found repository new"] })
        #expect(await eventually { player.store.statuses.count == 2 })
    }

    @Test("50 repositories: four reads at once, and every one in the end")
    func many() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        let repos = (0..<50).map { Samples.repo("/m/\($0)", relativePath: "\($0)") }
        player.folders["/m"] = repos
        let store = player.store
        let opening = Task { await store.open(folderPath: "/m") }
        for done in 0..<50 {
            #expect(await eventually { player.held.count == min(4, 50 - done) })
            #expect(await eventually { store.loadingChanges == LoadingChanges(done: done, total: 50) })
            try #require(!player.held.isEmpty)
            player.answerStatus(player.held.removeFirst(), files: 1)
        }
        #expect(await opening.value)
        #expect(store.changeCount == 50)
        #expect(Set(store.statuses.keys) == Set(repos.map(\.root)))
        #expect(store.loadingChanges == nil)
    }

    // MARK: Workspace files

    @Test("opens a workspace file, tells of missing folders, and keeps the file in step")
    func workspaceFile() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let store = player.store
        #expect(await store.openWorkspaceFile(filePath: "/x/w.code-workspace") == false)
        #expect(store.problem?.title == "Could not open w.code-workspace")
        player.workspaceFile = WorkspaceFile(name: "w", folders: [], missing: ["gone"])
        #expect(await store.openWorkspaceFile(filePath: "/x/w.code-workspace") == false)
        #expect(store.problem?.title == "The workspace file lists no folders that exist")

        player.workspaceFile = WorkspaceFile(name: "w", folders: ["/a", "/b"], missing: ["gone", "../é"])
        #expect(await store.openWorkspaceFile(filePath: "/x/w.code-workspace"))
        #expect(store.problems.map(\.title) == ["2 folders were not found"])
        #expect(store.problem?.detail == "gone\n../é")
        #expect(store.workspace?.id == "/x/w.code-workspace")
        #expect(store.workspace?.name == "w")
        await store.addFolder(folderPath: "/c")
        await store.removeFolder(root: "/a")
        let written = [["/x/w.code-workspace", "/a", "/b", "/c"], ["/x/w.code-workspace", "/b", "/c"]]
        #expect(player.written == written)
        player.canWrite = false
        await store.removeFolder(root: "/c")
        #expect(store.folders.count == 1)
        #expect(store.problems.contains { $0.title == "Could not update the workspace file" })
        #expect(await store.open(folderPath: "/a"))
        #expect(store.workspaceFile == nil)
    }

    @Test("saves the workspace, which then has the file's id and still its active repository")
    func saves() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        let store = player.store
        var remembered: [String: String] = [:]
        store.rememberedRepository = { remembered[$0] }
        store.rememberRepository = { remembered[$0] = $1 }
        #expect(await store.saveWorkspaceAs(filePath: "/x/none") == false)
        await store.open(folderPaths: ["/a", "/b"])
        await store.setActiveRepository(root: tool.root)
        #expect(await store.saveWorkspaceAs(filePath: "/x/my work"))
        let file = "/x/my work.nibtree-workspace"
        #expect(player.written == [[file, "/a", "/b"]])
        #expect(store.workspace?.name == "my work")
        #expect(remembered == ["/a\n/b": tool.root, file: tool.root])
        #expect(player.notes == [WorkspaceNote(.success, "Saved workspace my work", detail: file)])
        player.canWrite = false
        #expect(await store.saveWorkspaceAs(filePath: "/full/disk") == false)
        #expect(store.problem?.title == "Could not save workspace")
        #expect(store.workspaceFile == file)
        // The repository that was active comes back with the workspace.
        #expect(await store.open(folderPaths: ["/a", "/b"]))
        #expect(store.activeRepository == tool)
    }

    @Test("a repository made in the folder becomes the active one")
    func initializes() async throws {
        let player = try makePlayer()
        defer { player.stop() }
        await player.store.open(folderPath: "/c")
        await player.store.initializeRepository(in: "/c")
        #expect(player.store.activeRepository?.root == "/c")
        #expect(player.store.activeStatus != nil)
        #expect(player.notes.map(\.title) == ["Initialized a repository in c"])
    }
}
