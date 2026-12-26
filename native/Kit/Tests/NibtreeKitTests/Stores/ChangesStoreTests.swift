import Testing

@testable import NibtreeKit

/// What a person does in the Changes list, and the steps of a picture scene, which do the same.
@MainActor
@Suite("Changes store")
struct ChangesStoreTests {
    private let web = Samples.repo("/work/apps/web", relativePath: "apps/web")
    private let api = Samples.repo("/work/apps/api", relativePath: "apps/api")
    private let docs = Samples.repo("/work/docs", relativePath: "docs")

    /// web with one staged and one unstaged file, api with one unstaged file, docs without changes.
    private func makeWorkspace() -> WorkspaceStore {
        let workspace = WorkspaceStore(client: CoreClient(transport: FakeCore()))
        workspace.folders = [WorkspaceFolder(root: "/work", name: "work")]
        workspace.repositories = [web, api, docs]
        workspace.activeRepository = web
        workspace.statuses = [
            web.root: Samples.status([
                Samples.file("src/a.ts", staged: .modified, unstaged: nil), Samples.file("src/b.ts"),
            ]),
            api.root: Samples.status([Samples.file("x.ts")]),
            docs.root: Samples.status([]),
        ]
        return workspace
    }

    private func file(_ repo: RepoInfo, _ path: String, _ area: ChangeArea = .unstaged) -> FileSelection {
        FileSelection(repoRoot: repo.root, path: path, area: area)
    }

    @Test("a folded repository's files cannot be selected, and a selection in it goes to the nearest row")
    func foldedRepository() throws {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        changes.select(file(web, "src/b.ts"), in: changes.list(of: workspace))
        #expect(changes.list(of: workspace).selected == file(web, "src/b.ts"))
        let heading = try #require(changes.list(of: workspace).rows.first)
        changes.toggle(heading)
        #expect(changes.list(of: workspace).selectable == [file(api, "x.ts")])
        changes.toggle(try #require(changes.list(of: workspace).rows.first))
        #expect(changes.list(of: workspace).selectable.count == 3)
    }

    @Test("a repository that is alone shows its files, also when it was folded beside others")
    func aloneAfterFolding() throws {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        changes.toggle(try #require(changes.list(of: workspace).rows.first))
        workspace.repositories = [web]
        let list = changes.list(of: workspace)
        #expect(!list.isNested)
        #expect(list.selectable.count == 2)
        #expect(list.rows.count == 4)
    }

    @Test("the arrow keys select, stop at both ends, and do nothing in an empty list")
    func arrowKeys() {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        #expect(changes.moveSelection(by: 1, in: changes.list(of: workspace)))
        #expect(changes.selection == file(web, "src/a.ts", .staged))
        for _ in 0..<5 {
            #expect(changes.moveSelection(by: 1, in: changes.list(of: workspace)))
        }
        #expect(changes.selection == file(api, "x.ts"))
        #expect(changes.lastIndex == 2)
        #expect(!ChangesStore().moveSelection(by: 1, in: changes.list([])))
    }

    // MARK: Scenes

    @Test("a scene folds a repository, a group and the clean ones, and selects a file")
    func sceneSteps() throws {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        #expect(changes.list(of: workspace).rows.count == 10)
        try changes.fold(.cleanRepositories, in: workspace)
        #expect(changes.list(of: workspace).rows.count == 9)
        try changes.fold(.group(.staged, repository: "apps/web"), in: workspace)
        #expect(changes.list(of: workspace).rows.count == 8)
        try changes.fold(.repository("apps/api"), in: workspace)
        #expect(changes.list(of: workspace).rows.count == 6)
        let wanted = FileSelection(repoRoot: "apps/web", path: "src/b.ts", area: .unstaged)
        try changes.select(wanted, in: workspace)
        #expect(changes.list(of: workspace).selected == file(web, "src/b.ts"))
    }

    @Test("a step that finds nothing says so")
    func sceneStepsWithoutTarget() {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        #expect(throws: SceneProblem("No repository at \"apps/gone\"")) {
            try changes.fold(.repository("apps/gone"), in: workspace)
        }
        #expect(throws: SceneProblem.self) {
            try changes.fold(.group(.conflicts, repository: "apps/web"), in: workspace)
        }
        #expect(throws: SceneProblem("No staged file \"x.ts\" in the list")) {
            try changes.select(FileSelection(repoRoot: "apps/api", path: "x.ts", area: .staged), in: workspace)
        }
    }

    @Test("the words on the screen: names, groups and files, without what is folded")
    func shownWords() throws {
        let (workspace, changes) = (makeWorkspace(), ChangesStore())
        let words = changes.shownWords(in: workspace)
        #expect(words.starts(with: ["work", "web", "main", "web", "Staged", "a.ts", "Changes", "b.ts"]))
        #expect(words.contains("docs"))
        try changes.fold(.cleanRepositories, in: workspace)
        #expect(!changes.shownWords(in: workspace).contains("docs"))
        #expect(changes.shownWords(in: workspace, openMenu: .repository).contains("docs"))
    }

    @Test("says what is still read: the folder, the statuses, one repository; nothing when it failed")
    func unfinished() {
        let workspace = makeWorkspace()
        #expect(workspace.unfinished == nil)
        workspace.statuses[docs.root] = nil
        #expect(workspace.unfinished == "reading the status of docs")
        workspace.problems = [WorkspaceProblem(source: .status(repoRoot: docs.root), title: "", detail: "")]
        #expect(workspace.unfinished == nil)
        workspace.loadingChanges = LoadingChanges(done: 1, total: 3)
        #expect(workspace.unfinished == "Reading changes 2 of 3")
        workspace.openingCard = OpeningProgress.opening(folderPaths: ["/work"])
        #expect(workspace.unfinished == "Opening work")
    }

    @Test("a scene that never comes to rest ends with the reason")
    func neverAtRest() async throws {
        var asked = 0
        try await SceneWait.untilDone(within: .seconds(10), every: .milliseconds(1)) {
            asked += 1
            return asked < 3 ? "asked \(asked)" : nil
        }
        #expect(asked == 3)
        do {
            try await SceneWait.untilDone(within: .milliseconds(30), every: .milliseconds(5)) { "still reading" }
            Issue.record("It came to rest")
        } catch let problem as SceneProblem {
            #expect(problem.description.hasSuffix("still reading"))
        }
    }
}
