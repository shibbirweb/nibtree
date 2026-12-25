import Testing

@testable import NibtreeKit

/// Which problems are told, how often, and which one stands in the window.
@MainActor
@Suite("Workspace store, telling what goes wrong", .timeLimit(.minutes(1)))
struct WorkspaceTellingTests {
    private let web = Samples.repo("/a/web", relativePath: "web")
    private let api = Samples.repo("/a/api", relativePath: "api")

    private func makePlayer() async throws -> StorePlayer {
        let player = try StorePlayer(holds: false)
        player.folders["/a"] = [api, web]
        await player.store.open(folderPath: "/a")
        return player
    }

    @Test("a status that fails again and again is told once, until it works again")
    func repeated() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let store = player.store
        #expect(store.activeRepository == api)
        player.statusFailure = "locked"
        for _ in 0..<5 {
            await store.readStatus(of: api.root)
        }
        // Another reason is no news either: it did not work in between.
        player.statusFailure = "still locked"
        await store.readStatus(of: api.root)
        #expect(player.notes == [WorkspaceNote(.error, "Could not read status", detail: "locked")])
        #expect(store.problem?.detail == "still locked")
        player.statusFailure = nil
        await store.readStatus(of: api.root)
        #expect(store.problems.isEmpty)
        player.statusFailure = "locked"
        await store.readStatus(of: api.root)
        #expect(player.notes.count == 2)
    }

    @Test("only the active repository's status is told; another one's once it is active")
    func others() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        player.statusFailure = "locked"
        await player.store.readStatus(of: web.root)
        #expect(player.notes.isEmpty)
        #expect(player.store.problems.count == 1)
        await player.store.setActiveRepository(root: web.root)
        #expect(player.notes.map(\.title) == ["Could not read status"])
    }

    @Test("what a person asked for is told each time, with the repository it was for")
    func asked() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        for _ in 0..<2 {
            await player.store.run("Push", in: web.root, failure: "Could not push main") { _ in
                throw CoreError(kind: .command, message: "rejected")
            }
        }
        let note = WorkspaceNote(.error, "Could not push main", detail: "rejected", source: "web")
        #expect(player.notes == [note, note])
        await player.store.open(folderPath: "/gone")
        await player.store.open(folderPath: "/gone")
        #expect(player.notes.map(\.title).suffix(2) == ["Could not open gone", "Could not open gone"])
        #expect(player.store.banner == nil)
    }

    @Test("an event nobody can read has no toast in the current app: it stands in the window")
    func standing() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        player.core.send(RepoChangedEvent.name, to: .window("test"))
        #expect(await eventually { player.store.banner != nil })
        #expect(player.store.banner?.title == "Could not follow a change on disk")
        #expect(player.notes.isEmpty)
    }

    @Test("a workspace file tells of missing folders as news, and of none left as an error")
    func workspaceFile() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        player.workspaceFile = WorkspaceFile(name: "w", folders: [], missing: ["gone"])
        await player.store.openWorkspaceFile(filePath: "/x/w.code-workspace")
        #expect(player.notes == [
            WorkspaceNote(.info, "1 folder was not found", detail: "gone"),
            WorkspaceNote(.error, "The workspace file lists no folders that exist"),
        ])
    }

    @Test("the status bar is about the selected change's repository with Auto, else about the active one")
    func shown() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let (store, changes) = (player.store, ChangesStore())
        #expect(store.screenRepository(changes) == .active)
        #expect(store.shownRepository(changes, isAuto: true) == .repository(api))
        store.statuses[web.root] = Samples.status([Samples.file("é.ts")])
        try changes.select(FileSelection(repoRoot: "web", path: "é.ts", area: .unstaged), in: store)
        #expect(store.screenRepository(changes) == .repository(root: web.root))
        #expect(store.shownRepository(changes, isAuto: true) == .repository(web))
        #expect(store.shownRepository(changes, isAuto: false) == .repository(api))
        store.closeWorkspace()
        #expect(store.shownRepository(changes, isAuto: true) == .nothing)
    }
}
