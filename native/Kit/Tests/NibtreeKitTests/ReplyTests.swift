import Foundation
import Testing

@testable import NibtreeKit

/// Every typed command on the messy demo (native/scripts/make-messy-demo.sh), with `ReplyCheck` for the fields.
@Suite(
    "Replies on the messy demo", .timeLimit(.minutes(5)),
    .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
struct ReplyTests {
    private static let atlas = "projekte & ünïcode/atlas – 日本語 🌳 [v2.0]"
    private static let longName = "a-repository-with-a-name-of-more-than-eighty-characters"
        + "-that-no-header-or-menu-can-show-in-full"
    /// Relative to the demo, parents before children as the core sorts them.
    private static let repositories = [
        "apps/api", "apps/web", "apps/web/packages/ui", "apps/web/plain/one/two/tool", "libs/shared", atlas,
        "\(atlas)/inner work/a folder/inner repository", "\(atlas)/modules/shared kit", "states/\(longName)",
        "states/detached-head", "states/no-commits",
    ]

    private func demo() throws -> String {
        try #require(RealCore.messyDemo)
    }

    /// The root of a repository of the demo, as the core writes it.
    private func root(_ relativePath: String, _ client: CoreClient) async throws -> String {
        let workspace = try await client.openWorkspace(folderPath: demo())
        return try #require(workspace.repos.first { $0.relativePath == relativePath }).root
    }

    private func status(_ relativePath: String) async throws -> RepoStatus {
        let client = try RealCore.client()
        let snapshot = try await client.getStatus(repoPath: root(relativePath, client))
        return try #require(snapshot.status)
    }

    // MARK: Fields

    @Test("open_workspace and discover_repositories find every repository")
    func workspace() async throws {
        let client = try RealCore.client()
        var opening = ReplyCheck("open_workspace")
        let workspace = try await opening.run(client, ["folderPath": demo()], as: WorkspaceInfo.self)
        #expect(opening.problems == [])
        #expect(workspace.repos.map(\.relativePath) == Self.repositories)
        #expect(workspace.repos.filter(\.submodule).map(\.relativePath) == ["\(Self.atlas)/modules/shared kit"])
        #expect(workspace.repos.filter(\.worktree).isEmpty)
        #expect(workspace.repos.allSatisfy { $0.root == "\(workspace.root)/\($0.relativePath)" })
        #expect(try await client.openWorkspace(folderPath: demo()) == workspace)

        var looking = ReplyCheck("discover_repositories")
        let found = try await looking.run(client, ["workspaceRoot": workspace.root], as: [RepoInfo].self)
        #expect(looking.problems == [])
        #expect(found == workspace.repos)
        #expect(try await client.discoverRepositories(workspaceRoot: workspace.root) == found)
    }

    @Test("get_status and get_refs of every repository have no field Swift lacks")
    func fields() async throws {
        let client = try RealCore.client()
        var statuses = ReplyCheck("get_status", leftOut: ["status.bisect": "no repository here is in a bisect"])
        var refs = ReplyCheck("get_refs")
        for repo in try await client.openWorkspace(folderPath: demo()).repos {
            let snapshot = try await statuses.run(client, ["repoPath": repo.root], as: StatusSnapshot.self)
            #expect(snapshot.status?.bisect == nil)
            for file in snapshot.status?.files ?? [] {
                #expect(file.staged.map { ChangeKind.known.contains($0) } != false)
                #expect(file.unstaged.map { ChangeKind.known.contains($0) } != false)
            }
            let same = try await client.getStatus(repoPath: repo.root, knownHash: snapshot.hash)
            #expect(same == StatusSnapshot(hash: snapshot.hash, status: nil))
            let found = try await refs.run(client, ["repoPath": repo.root], as: Refs.self)
            #expect(try await client.getRefs(repoPath: repo.root) == found)
        }
        #expect(statuses.problems == [])
        #expect(refs.problems == [])
    }

    // MARK: States

    @Test("a folder without a repository")
    func plainFolder() async throws {
        let client = try RealCore.client()
        let workspace = try await client.openWorkspace(folderPath: "\(demo())/zz plain folder")
        #expect(workspace.name == "zz plain folder")
        #expect(workspace.repos.isEmpty)
    }

    @Test("a repository without a commit")
    func noCommits() async throws {
        let client = try RealCore.client()
        let status = try await self.status("states/no-commits")
        #expect(status.head.unborn)
        #expect(status.head.branch == "main")
        #expect(status.head.shortId == nil)
        #expect(status.files.map(\.path) == ["staged.txt", "untracked ü.txt"])
        #expect(status.files.map(\.staged) == [.added, nil])
        #expect(status.files.map(\.unstaged) == [nil, .untracked])
        let refs = try await client.getRefs(repoPath: root("states/no-commits", client))
        #expect(refs == Refs(local: [], remote: [], tags: [], remotes: []))
    }

    @Test("a detached HEAD")
    func detachedHead() async throws {
        let client = try RealCore.client()
        let status = try await self.status("states/detached-head")
        #expect(status.head.branch == nil)
        #expect(status.head.shortId != nil)
        #expect(!status.head.unborn)
        #expect(status.files.isEmpty)
        let refs = try await client.getRefs(repoPath: root("states/detached-head", client))
        #expect(refs.local.map(\.isHead) == [false])
    }

    @Test("a merge stopped with conflicts")
    func conflicts() async throws {
        let status = try await self.status("apps/api")
        #expect(status.op.kind == .merge)
        #expect(status.files.contains { $0.conflicted && $0.path == "src/app.ts" })
        #expect(status.files.contains { !$0.conflicted })
    }

    @Test("every kind of change, with difficult names")
    func changes() async throws {
        let status = try await self.status(Self.atlas)
        #expect(status.head.upstream == "origin/main")
        #expect(status.head.ahead == 1)
        #expect(status.head.behind == 1)
        #expect(status.op.kind == .none)

        let files = Dictionary(uniqueKeysWithValues: status.files.map { ($0.path, $0) })
        let renamed = try #require(files["docs/new name ü 文件.md"])
        #expect(renamed.staged == .renamed)
        #expect(renamed.origPath == "docs/old name é.md")
        #expect(files["docs/deleted-and-staged.md"]?.staged == .deleted)
        #expect(files["docs/deleted.md"]?.unstaged == .deleted)
        #expect(files["docs/becomes-a-link.md"]?.unstaged == .typechange)
        #expect(files["LICENSE"]?.staged == .modified)
        #expect(files["LICENSE"]?.unstaged == .modified)
        #expect(files["src/neu ü 新しい 🌱.ts"]?.unstaged == .untracked)
        #expect(files["ignored/output.log"] == nil)
        let kit = try #require(files["modules/shared kit"]?.submodule)
        #expect(kit == SubmoduleChange(newCommits: true, modifiedContent: true, untrackedContent: true))
        // Nothing else: the 3000 files and the other names are as they were committed.
        #expect(files.keys.filter { !$0.hasPrefix("inner work/") }.count == 8)
    }

    @Test("branches, tags and remotes with difficult names")
    func refs() async throws {
        let client = try RealCore.client()
        let refs = try await client.getRefs(repoPath: root(Self.atlas, client))
        #expect(refs.remotes == ["origin"])
        #expect(Set(refs.tags) == ["v1.0", "release/日本語-2.0"])
        #expect(refs.local.count == 3)
        let main = try #require(refs.local.first { $0.isHead })
        #expect(main.name == "main")
        #expect(main.upstream == "origin/main")
        #expect(main.ahead == 1)
        #expect(main.behind == 1)
        #expect(refs.remote.contains(
            RemoteBranch(name: "origin/feature/ünïcode-日本語", remote: "origin", branch: "feature/ünïcode-日本語")))
    }
}

@Suite("Messy demo")
struct MessyDemoTests {
    @Test(
        "CI made the messy demo, so the tests on it are not skipped",
        .enabled(if: ProcessInfo.processInfo.environment["CI"] != nil, "Only in CI"))
    func isThere() throws {
        let demo = try #require(RealCore.messyDemo)
        #expect(FileManager.default.fileExists(atPath: "\(demo)/states/no-commits/.git"))
    }
}
