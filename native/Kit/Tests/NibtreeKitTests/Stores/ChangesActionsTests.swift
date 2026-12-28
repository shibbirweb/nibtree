import Testing

@testable import NibtreeKit

/// The keys, the selection and the places of the Changes list, on a core that the test plays.
@MainActor
@Suite("Changes actions", .serialized)
struct ChangesActionsTests {
    private let web = Samples.repo("/work/a web", relativePath: "a web")
    private let api = Samples.repo("/work/b api", relativePath: "b api")

    private func start() async throws -> (player: StorePlayer, changes: ChangesStore) {
        let player = try StorePlayer(holds: false)
        player.folders["/work"] = [web, api]
        await player.store.open(folderPath: "/work")
        player.store.statuses = [
            web.root: Samples.status([Samples.file("a.ts"), Samples.file("b.ts"), Samples.file("c.ts")]),
            api.root: Samples.status([Samples.file("x.ts")]),
        ]
        let changes = ChangesStore()
        changes.connect(to: player.store)
        player.commands = []
        return (player, changes)
    }

    private func file(_ repo: RepoInfo, _ path: String, _ area: ChangeArea = .unstaged) -> FileSelection {
        FileSelection(repoRoot: repo.root, path: path, area: area)
    }

    @Test("the selection follows a file for good, and goes to the row beside one that is gone")
    func following() async throws {
        let (player, changes) = try await start()
        defer { player.stop() }
        changes.select(file(web, "b.ts"), in: changes.list(of: player.store))
        #expect(changes.workedIn == web.root)
        let staged = Samples.file("b.ts", staged: .modified, unstaged: nil)
        player.store.statuses[web.root] = Samples.status([Samples.file("a.ts"), staged, Samples.file("c.ts")])
        #expect(await eventually { changes.selection == file(web, "b.ts", .staged) })
        player.store.statuses[web.root] = Samples.status([Samples.file("a.ts"), Samples.file("c.ts")])
        #expect(await eventually { changes.selection == file(web, "a.ts") })
        player.store.statuses[web.root] = Samples.status([
            Samples.file("a.ts"), Samples.file("b.ts"), Samples.file("c.ts"),
        ])
        try await Task.sleep(for: .milliseconds(50))
        #expect(changes.list(of: player.store).selected == file(web, "a.ts"))
        player.store.statuses = [web.root: Samples.status([]), api.root: Samples.status([])]
        #expect(await eventually { changes.selection == nil })
    }

    @Test("Return stages the selected file of a repository that is not active; one that is held counts once")
    func keys() async throws {
        let (player, changes) = try await start()
        defer { player.stop() }
        #expect(player.store.activeRepository == web)
        for _ in 0..<4 {
            #expect(changes.press(.down))
        }
        #expect(changes.selection == file(api, "x.ts"))
        #expect(changes.press(.activate, isRepeat: true))
        try await Task.sleep(for: .milliseconds(50))
        #expect(!player.commands.contains("stage_files"))
        #expect(changes.press(.activate))
        #expect(await eventually { player.commands.contains("stage_files") })
        #expect(await eventually { player.commands.contains("get_status") && !changes.isBusy })
        #expect(player.store.activeRepository == web)
        #expect(changes.workedIn == api.root)
    }

    @Test("while something runs, nothing more starts")
    func busy() async throws {
        let (player, changes) = try await start()
        defer { player.stop() }
        player.holdsAlso = ["stage_files"]
        let first = Task { await changes.stage([Samples.file("a.ts")], in: web.root) }
        #expect(await eventually { !player.held.isEmpty })
        #expect(changes.isBusy)
        await changes.stage([Samples.file("b.ts")], in: web.root)
        await changes.unstage([Samples.file("b.ts")], in: web.root)
        await changes.discard([Samples.file("b.ts")], in: web.root)
        #expect(changes.host.dialogs.active == nil)
        #expect(player.commands.filter { $0.hasSuffix("stage_files") }.count == 1)
        player.answer(player.held[0])
        await first.value
        #expect(!changes.isBusy)
    }

    @Test("a discard asks, and does nothing after a no or for files that changed since")
    func discarding() async throws {
        let (player, changes) = try await start()
        defer { player.stop() }
        for answer in [nil, WindowDialogs.Answer.confirmed] {
            let running = Task { await changes.discard([Samples.file("a.ts")], in: web.root) }
            #expect(await eventually { changes.host.dialogs.active != nil })
            // A key while it is open is not for the list.
            #expect(!changes.press(.down))
            changes.host.dialogs.answer(try #require(changes.host.dialogs.active).id, with: answer)
            await running.value
        }
        // The core says that nothing is changed anymore.
        #expect(!player.commands.contains("discard_files"))
        #expect(player.notes.map(\.title) == ["Nothing was discarded"])
    }

    @Test("Back goes to a row that was picked, in a panel and a group that show, and passes one that is gone")
    func places() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (store, changes) = (window.player.store, ChangesStore())
        let repo = Samples.repo("/w")
        store.repositories = [repo]
        store.statuses = [repo.root: Samples.status([Samples.file("a.ts"), Samples.file("b.ts")])]
        changes.connect(to: store)
        let navigation = NavigationStore(texts: window.texts)
        changes.serve(navigation)
        var shows = 0
        changes.host.showPanel = { shows += 1 }
        for path in ["a.ts", "b.ts"] {
            changes.pick(file(repo, path), in: changes.list(of: store))
        }
        changes.layout.toggle(.unstaged, in: repo.root)
        await navigation.goBack()
        #expect(changes.selection == file(repo, "a.ts"))
        #expect(shows == 1 && changes.reveals == 1)
        #expect(changes.layout.isOpen(.unstaged, in: repo.root))
        // What was typed on the way goes nowhere, such as a Delete.
        #expect(!navigation.hasCome)
        store.statuses = [repo.root: Samples.status([Samples.file("a.ts")])]
        await navigation.goForward()
        #expect(changes.selection == file(repo, "a.ts"))
        #expect(window.notes == ["Nothing left to go forward to"])
    }

    @Test("a status that comes in builds the rows of its repository only")
    func memory() async throws {
        let (player, changes) = try await start()
        defer { player.stop() }
        _ = changes.list(of: player.store)
        let before = changes.memory.builds
        _ = changes.list(of: player.store)
        changes.select(file(web, "a.ts"), in: changes.list(of: player.store))
        #expect(changes.memory.builds == before)
        player.store.statuses[api.root] = Samples.status([Samples.file("y.ts")])
        #expect(changes.list(of: player.store).rows.contains { $0.id.hasSuffix("y.ts") })
        #expect(changes.memory.builds == before + 1)
        changes.layout.toggle(.unstaged, in: web.root)
        #expect(!changes.list(of: player.store).rows.contains { $0.id.hasSuffix("a.ts") })
    }

    @Test("the room between groups, repositories and the clean ones")
    func rooms() {
        let both = Samples.status([Samples.file("a.ts", staged: .modified), Samples.file("b.ts")])
        let sections = [
            RepoSection(repo: web, status: both), RepoSection(repo: api, status: both),
            RepoSection(repo: Samples.repo("/work/docs"), status: Samples.status([])),
        ]
        let rooms = ChangeRoom.rooms(ChangeRow.rows(sections, layout: ChangesLayout()))
        #expect(
            rooms == [
                "unstaged\n/work/a web": .group, "repository\n/work/b api": .repository, "unstaged\n/work/b api": .group,
                "clean": .cleanRepositories,
            ])
    }
}
