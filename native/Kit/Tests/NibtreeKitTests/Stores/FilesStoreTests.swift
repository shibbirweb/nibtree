import Foundation
import Testing

@testable import NibtreeKit

/// The Files panel's store over a core that the test plays.
@MainActor
@Suite("Files store", .timeLimit(.minutes(2)))
struct FilesStoreTests {
    /// The folder "/w" with src/lib/a.ts, src/b.ts and README.md, open and shown.
    private func open(_ folders: [String] = ["/w"]) async throws -> (StorePlayer, FilesStore) {
        let player = try StorePlayer(holds: false)
        player.folders = ["/w": [], "/v": []]
        player.entries = [
            "/w": Samples.entries("src/", "README.md"), "/w/src": Samples.entries("lib/", "b.ts"),
            "/w/src/lib": Samples.entries("a.ts"), "/v": Samples.entries("v.txt"),
        ]
        let files = FilesStore(workspace: player.store, refreshDelay: .milliseconds(100))
        await player.store.open(folderPaths: folders)
        files.show()
        #expect(await rest(files))
        return (player, files)
    }

    private func rest(_ files: FilesStore) async -> Bool {
        // A change of the workspace is seen a moment after it.
        try? await Task.sleep(for: .milliseconds(50))
        return await eventually { files.unfinished == nil }
    }

    private func rows(_ files: FilesStore) -> [String] { files.shownEntries.map(\.path) }

    private func entry(_ path: String, _ files: FilesStore) throws -> TreeEntry {
        try #require(files.shownEntries.first { $0.path == path })
    }

    @Test("reads a folder when it opens, and drops what was below it when it closes")
    func opensAndCloses() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        #expect(rows(files) == ["/w/src", "/w/README.md"])
        #expect(player.listed == [ListCall(root: "/w", dirPaths: [""], known: [:])])
        files.activate(try entry("/w/src", files))
        #expect(await rest(files))
        files.activate(try entry("/w/src/lib", files))
        #expect(await rest(files))
        #expect(rows(files) == ["/w/src", "/w/src/lib", "/w/src/lib/a.ts", "/w/src/b.ts", "/w/README.md"])
        #expect(player.listed.map(\.dirPaths) == [[""], ["src"], ["src/lib"]])
        files.activate(try entry("/w/src", files))
        #expect(rows(files) == ["/w/src", "/w/README.md"])
        #expect(files.tree.children.count == 1)
        #expect(files.selection == .only(PathKey("/w/src")))
    }

    @Test("a double click on a folder toggles it three times, as in the current app")
    func doubleClick() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        let folder = try entry("/w/src", files)
        // Both clicks, then what the tree does by itself.
        files.click(folder, command: false, shift: false)
        files.click(folder, command: false, shift: false)
        files.setExpanded(files.expandedPaths + ["/w/src"])
        #expect(await rest(files))
        #expect(rows(files) == ["/w/src", "/w/src/lib", "/w/src/b.ts", "/w/README.md"])
    }

    @Test("several folders: a row and one call for each, a new one opens, and one that goes takes its rows along")
    func severalFolders() async throws {
        let (player, files) = try await open(["/w", "/v"])
        defer { player.stop() }
        #expect(rows(files) == ["/w", "/w/src", "/w/README.md", "/v", "/v/v.txt"])
        #expect(Set(player.listed.map(\.root)) == ["/w", "/v"])
        #expect(player.listed.count == 2)
        files.selectOnly("/v/v.txt")
        await player.store.removeFolder(root: "/v")
        #expect(await rest(files))
        #expect(rows(files) == ["/w/src", "/w/README.md"])
        #expect(files.selection == .none)
        await player.store.addFolder(folderPath: "/v")
        #expect(await rest(files))
        #expect(rows(files) == ["/w", "/w/src", "/w/README.md", "/v", "/v/v.txt"])
        files.collapseAll()
        #expect(rows(files) == ["/w", "/v"])
        player.store.closeWorkspace()
        #expect(await rest(files))
        #expect(rows(files).isEmpty)
        #expect(files.tree.children.isEmpty)
    }

    @Test("many changes on disk are one read, which sends the stamps; without news nothing is made again")
    func refreshes() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        files.setExpanded(["/w", "/w/src"])
        #expect(await rest(files))
        _ = files.nodes
        let (calls, builds) = (player.listed.count, files.buildCount)
        for _ in 0..<5 {
            try player.entriesChanged("/w")
        }
        try player.entriesChanged("/elsewhere")
        #expect(await eventually { player.listed.count == calls + 1 })
        #expect(await rest(files))
        let known = ["": "src/README.md", "src": "lib/b.ts"]
        #expect(player.listed.last == ListCall(root: "/w", dirPaths: ["", "src"], known: known))
        _ = files.nodes
        #expect(files.buildCount == builds)
        player.entries["/w/src"] = Samples.entries("lib/", "b.ts", "neu é.ts")
        try player.entriesChanged("/w")
        #expect(await eventually { rows(files).contains("/w/src/neu é.ts") })
        #expect(files.buildCount == builds + 1)
        player.entries["/w/src"] = nil
        try player.entriesChanged("/w")
        #expect(await eventually { files.expandedPaths == ["/w"] })
    }

    @Test("an older answer never replaces a newer one, and one for a closed folder is dropped")
    func lateAnswers() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        player.holdsAlso = ["list_directories"]
        player.entries["/w"] = Samples.entries("old.txt")
        Task { await files.refresh() }
        #expect(await eventually { player.held.count == 1 })
        Task { await files.refresh() }
        #expect(await eventually { player.held.count == 2 })
        let calls = player.held
        player.entries["/w"] = Samples.entries("src/", "new.txt")
        player.answer(calls[1])
        #expect(await eventually { rows(files) == ["/w/src", "/w/new.txt"] })
        player.entries["/w"] = Samples.entries("old.txt")
        player.answer(calls[0])
        try await Task.sleep(for: .milliseconds(200))
        #expect(rows(files) == ["/w/src", "/w/new.txt"])

        player.held = []
        files.setExpanded(["/w", "/w/src"])
        #expect(await eventually { player.held.count == 1 })
        files.setExpanded(["/w"])
        player.answer(player.held[0])
        #expect(await eventually { files.unfinished == nil })
        #expect(files.tree.children.count == 1)
    }

    @Test("hidden it reads and holds nothing; shown again, the same folders are open after one call")
    func hidden() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        files.setExpanded(["/w", "/w/src"])
        #expect(await rest(files))
        let calls = player.listed.count
        // The panel moves to the other side: the new one shows before the old one goes.
        files.show()
        files.hide()
        #expect(files.tree.children.count == 2)
        files.hide()
        #expect(files.tree.children.isEmpty)
        try player.entriesChanged("/w")
        await files.refresh()
        try await Task.sleep(for: .milliseconds(300))
        #expect(player.listed.count == calls)
        files.show()
        #expect(await rest(files))
        #expect(rows(files) == ["/w/src", "/w/src/lib", "/w/src/b.ts", "/w/README.md"])
        #expect(player.listed.count == calls + 1)
    }

    @Test("3000 rows, opened and closed ten times, leave nothing behind")
    func manyRows() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        player.entries["/w/src"] = (0..<3000).map {
            DirEntry(name: "file \($0).txt", isDir: false, ignored: false, isRepo: false)
        }
        for _ in 0..<10 {
            files.setExpanded(["/w", "/w/src"])
            #expect(await rest(files))
            #expect(files.shownEntries.count == 3002)
            files.setExpanded(["/w"])
            #expect(files.shownEntries.count == 2)
        }
        #expect(files.tree.children.values.reduce(0) { $0 + $1.count } == 2)
        #expect(files.tree.expanded.count == 1)
    }

    @Test("a workspace folder that cannot be read says why, until it can")
    func rootError() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        #expect(files.emptyWords == "This folder is empty.")
        let entries = player.entries["/w"]
        player.entries["/w"] = nil
        await files.refresh()
        #expect(files.rootError == "Folder does not exist")
        files.hide()
        files.show()
        #expect(files.emptyWords.isEmpty)
        #expect(await rest(files))
        #expect(files.rootError == "Folder does not exist")
        player.entries["/w"] = entries
        await files.refresh()
        #expect(files.rootError == nil)
        #expect(rows(files).count == 2)
    }

    // MARK: Git's status

    @Test("a new status colors the rows without making them again, and a deleted file is a new row")
    func statuses() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        let store = player.store
        let repo = Samples.repo("/w")
        let show = { (hash: String, changed: [FileStatus]) in
            store.repositories = [repo]
            store.statusHashes["/w"] = hash
            store.statuses["/w"] = Samples.status(changed)
        }
        show("1", [Samples.file("README.md")])
        #expect(await rest(files))
        _ = files.nodes
        let builds = files.buildCount
        #expect(files.changes.mark(of: "/w/README.md")?.letter == "M")
        show("2", [Samples.file("README.md", unstaged: .untracked), Samples.file("src/b.ts")])
        #expect(files.changes.mark(of: "/w/README.md")?.letter == "U")
        #expect(files.changes.tone(of: "/w/src") == .modified)
        files.selectOnly("/w/src")
        _ = files.nodes
        #expect(files.buildCount == builds)
        show("3", [Samples.file("GONE.md", unstaged: .deleted)])
        #expect(rows(files) == ["/w/src", "/w/GONE.md", "/w/README.md"])
        #expect(files.buildCount == builds + 1)

        var opened: [String] = []
        files.openFile = { path, pin in opened.append("\(path) \(pin)") }
        let gone = try entry("/w/GONE.md", files)
        files.activate(gone)
        files.openPinned(gone)
        #expect(opened.isEmpty)
        #expect(player.notes.last?.title == "GONE.md was deleted")
    }

    @Test("next to a repository is its branch, or its commit without one")
    func branches() async throws {
        let (player, files) = try await open()
        defer { player.stop() }
        let repo = TreeEntry(name: "w", path: "/w", isDir: true, isRepo: true)
        #expect(files.branch(of: repo) == nil)
        player.store.statuses["/w"] = Samples.status([])
        #expect(files.branch(of: repo) == "main")
        #expect(files.branch(of: TreeEntry(name: "w", path: "/w", isDir: true)) == nil)
        player.store.statuses["/w"] = RepoStatus(
            head: Samples.head(branch: nil), op: Samples.status([]).op, bisect: nil, files: [])
        #expect(files.branch(of: repo) == "abc1234")
    }
}
