import Foundation
import Testing

@testable import NibtreeKit

/// The store over the real core.
@MainActor
@Suite("Workspace store", .timeLimit(.minutes(5)))
struct WorkspaceStoreTests {
    private func makeStore() throws -> WorkspaceStore {
        WorkspaceStore(
            client: try RealCore.client(), windowLabel: "store \(UUID().uuidString)", scanDelay: .milliseconds(200))
    }

    private func close(_ store: WorkspaceStore) {
        store.close()
        store.client.releaseWindow(store.windowLabel)
    }

    /// Runs `change` again and again until the store shows it: a watcher may miss what happens right after its start.
    private func follows(_ change: () throws -> Void, until isThere: () -> Bool) async throws -> Bool {
        for _ in 0..<40 {
            try change()
            if await eventually(within: .milliseconds(500), isThere) {
                return true
            }
        }
        return false
    }

    // MARK: The messy demo

    @Test(
        "the messy demo: every repository in order, with as many changes as git status counts",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func messyDemo() async throws {
        let store = try makeStore()
        defer { close(store) }
        let demo = try #require(RealCore.messyDemo)
        await store.open(folderPath: demo)
        #expect(store.problems.isEmpty)
        #expect(store.loadingChanges == nil)
        let paths = store.repositories.map(\.relativePath)
        #expect(paths.count == 11)
        let nested = ["apps/api", "apps/web", "apps/web/packages/ui", "apps/web/plain/one/two/tool", "libs/shared"]
        #expect(Array(paths.prefix(5)) == nested)
        for repo in store.repositories {
            let status = try #require(store.statuses[repo.root])
            let expected = try gitChangeCount(repo.root)
            #expect(status.files.count == expected, "\(repo.relativePath)")
        }
        #expect(store.changeCount == store.statuses.values.map(\.files.count).reduce(0, +))
        // The first one, as the folder is no repository itself.
        #expect(store.activeRepository?.relativePath == "apps/api")
        #expect(store.activeStatus?.op.kind == .merge)
        #expect(store.refs != nil)

        let detached = try #require(store.repositories.first { $0.relativePath == "states/detached-head" })
        await store.setActiveRepository(root: detached.root)
        #expect(store.activeRepository == detached)
        let branch = ChangeWords.headerBranch(store.activeStatus?.head)
        #expect(branch.hasPrefix("HEAD detached at "))
        #expect(store.refs?.local.map(\.isHead) == [false])
        await store.setActiveRepository(root: "/nowhere")
        #expect(store.activeRepository == detached)

        let unborn = try #require(store.repositories.first { $0.relativePath == "states/no-commits" })
        #expect(ChangeWords.headerBranch(store.statuses[unborn.root]?.head) == "main")

        let rows = ChangeRow.rows(
            ChangeSections.sections(store.repositories, statuses: store.statuses), layout: ChangesLayout())
        #expect(Set(rows.map(\.id)).count == rows.count)
        #expect(rows.contains { $0.id.hasPrefix("conflicts\n") })
    }

    @Test(
        "a folder without a repository",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func plainFolder() async throws {
        let store = try makeStore()
        defer { close(store) }
        let demo = try #require(RealCore.messyDemo)
        await store.open(folderPath: "\(demo)/zz plain folder")
        #expect(store.folders.map(\.name) == ["zz plain folder"])
        #expect(store.repositories.isEmpty)
        #expect(store.activeRepository == nil)
        #expect(store.problems.isEmpty)
        await store.refresh()
        #expect(store.problems.isEmpty)
    }

    // MARK: Changes on disk

    @Test("a file written on disk shows up, and one taken away goes")
    func fileOnDisk() async throws {
        let store = try makeStore()
        defer { close(store) }
        let repoPath = try await RealCore.newRepository(store.client)
        await store.open(folderPath: repoPath)
        #expect(store.activeRepository?.root == repoPath)
        #expect(store.changeCount == 0)
        var number = 0
        let appeared = try await follows {
            number += 1
            try RealCore.write("\(number)", to: "\(repoPath)/neu é 🌱.txt")
        } until: {
            store.changeCount == 1
        }
        #expect(appeared)
        #expect(store.activeStatus?.files.first?.unstaged == .untracked)
        try FileManager.default.removeItem(atPath: "\(repoPath)/neu é 🌱.txt")
        #expect(await eventually { store.changeCount == 0 })
    }

    @Test("a repository made in the open folder shows up, and goes when it is deleted")
    func repositoryOnDisk() async throws {
        let store = try makeStore()
        defer { close(store) }
        let folder = try await RealCore.newFolder(store.client)
        await store.open(folderPath: folder)
        #expect(store.repositories.isEmpty)
        // The core's scan may take longer than the next try, so any of them counts.
        var made: [String] = []
        let appeared = try await follows {
            let repoPath = "\(folder)/repo é \(made.count)"
            made.append(repoPath)
            for part in ["objects", "refs"] {
                try FileManager.default.createDirectory(
                    atPath: "\(repoPath)/.git/\(part)", withIntermediateDirectories: true)
            }
            try RealCore.write("ref: refs/heads/main\n", to: "\(repoPath)/.git/HEAD")
        } until: {
            !store.repositories.isEmpty
        }
        #expect(appeared)
        #expect(await eventually { store.repositories.count == made.count })
        #expect(await eventually { store.statuses.count == made.count })
        #expect(store.repositories.allSatisfy { made.contains($0.root) })
        for repoPath in made {
            try FileManager.default.removeItem(atPath: repoPath)
        }
        #expect(await eventually { store.repositories.isEmpty })
    }

    @Test("a folder that is deleted while it is open: the store says so by itself")
    func folderGone() async throws {
        let store = try makeStore()
        defer { close(store) }
        let repoPath = try await RealCore.newRepository(store.client)
        await store.open(folderPath: repoPath)
        try FileManager.default.removeItem(atPath: repoPath)
        #expect(await eventually { store.problem != nil })
        await store.refresh()
        #expect(store.problem?.title == "Could not scan for repositories")
        #expect(store.problem?.detail == "Folder does not exist: \(repoPath)")
    }

    @Test("a folder that is not there, and a file")
    func notOpened() async throws {
        let store = try makeStore()
        defer { close(store) }
        let folder = try await RealCore.newFolder(store.client)
        await store.open(folderPath: "\(folder)/gone")
        #expect(store.problem?.title == "Could not open gone")
        #expect(store.problem?.detail == "Folder does not exist: \(folder)/gone")
        try RealCore.write("", to: "\(folder)/file.txt")
        await store.open(folderPath: "\(folder)/file.txt")
        #expect(store.problem?.detail == "Not a folder: \(folder)/file.txt")
        #expect(store.folders.isEmpty)
        await store.open(folderPath: folder)
        #expect(store.problem == nil)
    }
}
