import Foundation
import Testing

@testable import NibtreeKit

/// The store's own rules, over a core the test plays: what is read, how much at once, and which answers count.
@MainActor
@Suite("Workspace store, order of answers", .timeLimit(.minutes(1)))
struct WorkspaceStoreOrderTests {
    private let first = Samples.repo("/a/first", relativePath: "first")
    private let second = Samples.repo("/a/second", relativePath: "second")

    @Test("reads four statuses at once, and the rest as those come in")
    func fewAtOnce() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        let repos = (0..<10).map { Samples.repo("/a/\($0)", relativePath: "\($0)") }
        player.folders["/a"] = repos
        let opening = Task { await player.store.open(folderPath: "/a") }
        #expect(await eventually { player.held.count == 4 })
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.held.count == 4)
        #expect(player.store.loadingChanges == LoadingChanges(done: 0, total: 10))
        player.answerStatus(player.held.removeFirst(), files: 1)
        #expect(await eventually { player.held.count == 4 })
        #expect(await eventually { player.store.loadingChanges == LoadingChanges(done: 1, total: 10) })
        player.holds = false
        player.held.forEach { player.answerStatus($0, files: 1) }
        _ = await opening.value
        #expect(player.store.statuses.count == 10)
        #expect(player.store.changeCount == 5)
        #expect(player.store.loadingChanges == nil)
        #expect(player.store.activeRepository == repos[0])
        #expect(player.store.refs?.remotes == [repos[0].root])
    }

    @Test("an answer for a folder that is no longer open is dropped")
    func otherFolder() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        player.folders = ["/a": [first], "/b": [Samples.repo("/b")]]
        let opening = Task { await player.store.open(folderPath: "/a") }
        #expect(await eventually { player.held.count == 1 })
        let late = player.held.removeFirst()
        player.holds = false
        await player.store.open(folderPath: "/b")
        player.answerStatus(late, files: 3)
        _ = await opening.value
        #expect(player.store.folders.map(\.root) == ["/b"])
        #expect(Array(player.store.statuses.keys) == ["/b"])
        #expect(player.store.changeCount == 0)
        #expect(player.commands.contains("unwatch_workspace"))
    }

    @Test("changes while a status is read cause one more read after it, with the hash it has by then")
    func changesMeanwhile() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        player.folders["/a"] = [first]
        let opening = Task { await player.store.open(folderPath: "/a") }
        #expect(await eventually { player.held.count == 1 })
        for _ in 0..<5 {
            try player.repoChanged(first)
        }
        // Events come in order, so all five are in once this one, which nobody can read, is told. A fixed wait is not
        // enough on a busy machine: a late event asks for a third read, which this test would never answer.
        player.core.send(RepoChangedEvent.name, to: .window("test"))
        #expect(await eventually { player.store.problem != nil })
        #expect(player.held.count == 1)
        player.answerStatus(player.held.removeFirst(), files: 2)
        #expect(await eventually { player.held.count == 1 })
        let second = try #require(player.held.first)
        #expect(player.argument("knownHash", of: second) == "2")
        // One read too many is a failure below, not a wait without an end.
        player.holds = false
        player.answer(second, StatusSnapshot(hash: "2", status: nil))
        _ = await opening.value
        #expect(player.commands.filter { $0 == "get_status" }.count == 2)
        #expect(player.store.changeCount == 2)
    }

    @Test("a folder that does not open leaves the open one, and the error is kept until it is closed")
    func failure() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        player.holds = false
        player.folders["/a"] = [first, second]
        await player.store.open(folderPath: "/a")
        await player.store.open(folderPath: "/gone")
        #expect(player.store.repositories == [first, second])
        #expect(player.store.openingCard == nil)
        let problem = try #require(player.store.problem)
        #expect(problem.title == "Could not open gone")
        #expect(problem.detail == "Folder does not exist: /gone")
        player.store.dismiss(problem)
        #expect(player.store.problem == nil)
    }

    @Test("a scan takes in new repositories and lets go of old ones, the active one too")
    func scan() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        player.holds = false
        player.folders["/a"] = [first]
        await player.store.open(folderPath: "/a")
        player.folders["/a"] = [second]
        let event = WorkspaceChangedEvent(
            workspaceRoot: "/a", reposChanged: true, structure: true, outsideRepos: false)
        // Several at once, as a clone makes them: one scan.
        for _ in 0..<3 {
            try player.send(event, name: WorkspaceChangedEvent.name)
        }
        #expect(await eventually { player.store.statuses[second.root] != nil })
        #expect(await eventually { player.store.refs?.remotes == [second.root] })
        #expect(player.store.repositories == [second])
        #expect(player.store.activeRepository == second)
        #expect(player.store.statuses.count == 1)
        #expect(player.commands.filter { $0 == "discover_repositories" }.count == 1)
    }

    @Test("closing forgets everything and drops what is still on its way")
    func closing() async throws {
        let player = try StorePlayer()
        defer { player.stop() }
        player.folders["/a"] = [first]
        let opening = Task { await player.store.open(folderPath: "/a") }
        #expect(await eventually { player.held.count == 1 })
        player.store.close()
        player.answerStatus(player.held.removeFirst(), files: 1)
        _ = await opening.value
        #expect(player.store.folders.isEmpty)
        #expect(player.store.repositories.isEmpty)
        #expect(player.store.statuses.isEmpty)
        #expect(player.store.activeRepository == nil)
        #expect(player.store.problems.isEmpty)
    }
}
