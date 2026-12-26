import Testing

@testable import NibtreeKit

/// `run` and `runOp`: busy, one refresh in the end, and what is told.
@MainActor
@Suite("Workspace store, work on a repository", .timeLimit(.minutes(1)))
struct WorkspaceRunningTests {
    private let web = Samples.repo("/a/web", relativePath: "web")
    private let api = Samples.repo("/a/api", relativePath: "api")
    private let refused = CoreError(kind: .command, message: "refused")

    /// Two repositories, `api` active, with everything read and no command counted yet.
    private func makePlayer() async throws -> StorePlayer {
        let player = try StorePlayer(holds: false)
        player.folders["/a"] = [api, web]
        await player.store.open(folderPath: "/a")
        player.commands = []
        return player
    }

    /// Ends when the test says so.
    @MainActor
    private final class Gate {
        private var waiting: CheckedContinuation<Void, Never>?
        var isWaiting: Bool { waiting != nil }

        func wait() async {
            await withCheckedContinuation { waiting = $0 }
        }

        func open() {
            waiting?.resume()
            waiting = nil
        }
    }

    @Test("shows its label, gives the result, and reads the active repository once after it")
    func runs() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let store = player.store
        let result: String? = await store.run(
            "Committing", success: { WorkspaceNote(.success, "Committed \($0)") },
            { repoPath in "\(repoPath) while \(store.busy ?? "idle")" })
        #expect(result == "/a/api while Committing")
        #expect(store.busy == nil)
        #expect(player.notes == [WorkspaceNote(.success, "Committed /a/api while Committing", source: "api")])
        #expect(player.commands.sorted() == ["get_refs", "get_status"])
        #expect(store.treeVersions == ["/a/api": 1])
    }

    @Test("tells an error and still reads the repository; the same work going well takes it away")
    func fails() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let store = player.store
        let result: Int? = await store.run("Push", in: web.root) { _ in throw refused }
        #expect(result == nil)
        #expect(store.busy == nil)
        #expect(store.problem?.title == "Push failed")
        #expect(store.problem?.detail == "refused")
        // The branches are only read for the active repository.
        #expect(player.commands == ["get_status"])
        await store.run("Push", in: web.root, failure: "Could not push") { _ in throw refused }
        #expect(store.problems.map(\.title) == ["Could not push"])
        await store.run("Push", in: web.root) { _ in }
        #expect(store.problems.isEmpty)
    }

    @Test("reads only what the work can have changed")
    func scopes() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        await player.store.run("Staging", refresh: .status) { _ in }
        #expect(player.commands == ["get_status"])
        player.commands = []
        await player.store.run("Looking", refresh: .nothing) { _ in }
        #expect(player.commands.isEmpty)
        #expect(player.store.treeVersions == ["/a/api": 1])
    }

    @Test("a second one starts while the first runs, and shows its own label until it ends")
    func second() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let store = player.store
        let (first, second) = (Gate(), Gate())
        let pushing = Task { await store.run("Pushing") { _ in await first.wait() } }
        #expect(await eventually { first.isWaiting })
        let staging = Task { await store.run("Staging", in: "/a/web") { _ in await second.wait() } }
        #expect(await eventually { second.isWaiting })
        #expect(store.busy == "Staging")
        second.open()
        _ = await staging.value
        #expect(store.busy == "Pushing")
        first.open()
        _ = await pushing.value
        #expect(store.busy == nil)
    }

    @Test("without a repository nothing runs")
    func nothing() async throws {
        let player = try StorePlayer(holds: false)
        defer { player.stop() }
        let result = await player.store.run("Pushing") { _ in 1 }
        #expect(result == nil)
        #expect(player.commands.isEmpty)
    }

    @Test("work that stops on conflicts is no error, and its repository becomes the active one")
    func conflicts() async throws {
        let player = try await makePlayer()
        defer { player.stop() }
        let store = player.store
        let stopped = await store.runOp("Merge", in: web.root, success: { _ in WorkspaceNote(.success, "Merged") }) {
            _ in OpOutcome(output: "", conflicts: true)
        }
        #expect(stopped?.conflicts == true)
        #expect(store.activeRepository == web)
        #expect(store.problems.isEmpty)
        let note = WorkspaceNote(
            .info, "Merge stopped with conflicts", detail: "Resolve them to continue.", source: "web")
        #expect(player.notes == [note])
        await store.runOp("Merge", success: { _ in WorkspaceNote(.success, "Merged") }) { _ in
            OpOutcome(output: "", conflicts: false)
        }
        #expect(player.notes.last == WorkspaceNote(.success, "Merged", source: "web"))
    }
}
