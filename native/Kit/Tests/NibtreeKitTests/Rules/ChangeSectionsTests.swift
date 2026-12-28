import Testing

@testable import NibtreeKit

/// The cases of `src/lib/views/changes/sections.test.ts`, and the flat rows the native list is made of.
@Suite("Change sections")
struct ChangeSectionsTests {
    private let web = Samples.repo("/work/apps/web", relativePath: "apps/web")
    private let api = Samples.repo("/work/apps/api", relativePath: "apps/api")
    private let docs = Samples.repo("/work/docs", relativePath: "docs")

    /// web with one staged and two unstaged files, api with two unstaged ones.
    private var sections: [RepoSection] {
        ChangeSections.sections(
            [web, api],
            statuses: [
                web.root: Samples.status([
                    Samples.file("a.ts", staged: .modified, unstaged: nil), Samples.file("b.ts"),
                    Samples.file("c.ts"),
                ]),
                api.root: Samples.status([Samples.file("x.ts"), Samples.file("y.ts")]),
            ])
    }

    private func row(_ repo: RepoInfo, _ path: String, _ area: ChangeArea = .unstaged) -> FileSelection {
        FileSelection(repoRoot: repo.root, path: path, area: area)
    }

    // MARK: Groups and sections

    @Test("splits conflicts, staged and unstaged, and lists a partly staged file twice")
    func groups() {
        let section = RepoSection(
            repo: web,
            status: Samples.status([
                Samples.file("a.ts", staged: .modified), Samples.file("b.ts", staged: .added, unstaged: nil),
                Samples.file("c.ts", unstaged: nil, conflicted: true), Samples.file("d.ts"),
            ]))
        #expect(section.files(in: .conflicts).map(\.path) == ["c.ts"])
        #expect(section.files(in: ChangeGroup.staged).map(\.path) == ["a.ts", "b.ts"])
        #expect(section.files(in: ChangeGroup.unstaged).map(\.path) == ["a.ts", "d.ts"])
        #expect(section.changeCount == 4)
        #expect(RepoSection(repo: web, status: nil).staged.isEmpty)
    }

    @Test("keeps the repositories' order, and parts those with changes from clean or loading ones")
    func split() {
        let sections = ChangeSections.sections(
            [web, api, docs],
            statuses: [web.root: Samples.status([Samples.file("a.ts")]), api.root: Samples.status([])])
        #expect(sections.map(\.id) == [web.root, api.root, docs.root])
        #expect(sections[2].status == nil)
        #expect(sections[2].changeCount == 0)
        let (changed, clean) = ChangeSections.split(sections)
        #expect(changed.map(\.repo.name) == ["web"])
        #expect(clean.map(\.repo.name) == ["api", "docs"])
    }

    @Test("shows a repository's path only when it adds something")
    func paths() {
        #expect(ChangeSections.showsRelativePath(web))
        #expect(!ChangeSections.showsRelativePath(Samples.repo("/work")))
        #expect(!ChangeSections.showsRelativePath(Samples.repo("/work/web", relativePath: "web")))
        #expect(ChangeSections.displayPath("src/a.ts", in: web, multiRepo: true) == "apps/web/src/a.ts")
        #expect(ChangeSections.displayPath("src/a.ts", in: Samples.repo("/work"), multiRepo: true) == "work/src/a.ts")
        #expect(ChangeSections.displayPath("src/a.ts", in: web, multiRepo: false) == "src/a.ts")
        #expect(ChangeSections.displayPath("src/a.ts", in: nil, multiRepo: true) == "src/a.ts")
    }

    // MARK: Selection

    @Test("the rows to select: staged, then unstaged of each repository, without the hidden groups")
    func selectableRows() {
        #expect(
            ChangeSelection.rows(sections) == [
                row(web, "a.ts", .staged), row(web, "b.ts"), row(web, "c.ts"), row(api, "x.ts"), row(api, "y.ts"),
            ])
        let shown = ChangeSelection.rows(sections) { repoRoot, group in repoRoot == web.root && group == .unstaged }
        #expect(shown.map(\.path) == ["a.ts", "x.ts", "y.ts"])
    }

    @Test("finds a file by its repository, so equal paths in two of them stay apart")
    func findFile() {
        #expect(ChangeSelection.file(row(api, "x.ts"), in: sections)?.path == "x.ts")
        #expect(ChangeSelection.file(row(web, "x.ts"), in: sections) == nil)
        #expect(ChangeSelection.file(row(docs, "x.ts"), in: sections) == nil)
    }

    private func resolve(_ current: FileSelection?, lastIndex: Int) -> FileSelection? {
        ChangeSelection.resolve(
            current, sections: sections, rows: ChangeSelection.rows(sections), lastIndex: lastIndex)
    }

    @Test("a selection stays, follows its file to the other side, or goes to the nearest row of its repository")
    func resolveSelection() {
        #expect(resolve(row(web, "b.ts"), lastIndex: 1) == row(web, "b.ts"))
        #expect(resolve(row(web, "a.ts"), lastIndex: 0) == row(web, "a.ts", .staged))
        // The last row of web went away: index 3 is api's first row, but web still has rows.
        #expect(resolve(row(web, "gone.ts"), lastIndex: 3) == row(web, "c.ts"))
        // A repository without rows: the index decides.
        #expect(resolve(row(docs, "gone.ts"), lastIndex: 3) == row(api, "x.ts"))
        #expect(resolve(nil, lastIndex: 99) == row(api, "y.ts"))
        #expect(ChangeSelection.resolve(row(web, "b.ts"), sections: [], rows: [], lastIndex: 0) == nil)
    }

    @Test("the arrow keys stop at both ends, and start at the end they come from")
    func moves() {
        let rows = ChangeSelection.rows(sections)
        #expect(ChangeSelection.moved(rows[0], by: 1, in: rows) == rows[1])
        #expect(ChangeSelection.moved(rows[0], by: -1, in: rows) == rows[0])
        #expect(ChangeSelection.moved(rows[4], by: 1, in: rows) == rows[4])
        #expect(ChangeSelection.moved(nil, by: 1, in: rows) == rows[0])
        #expect(ChangeSelection.moved(row(web, "gone.ts"), by: -1, in: rows) == rows[4])
        #expect(ChangeSelection.moved(rows[0], by: 1, in: []) == nil)
    }

    // MARK: The flat list

    private func ids(_ sections: [RepoSection], _ layout: ChangesLayout = ChangesLayout()) -> [String] {
        ChangeRow.rows(sections, layout: layout).map { $0.id.replacingNewlines }
    }

    @Test("several repositories: a heading, its groups and files, then the clean ones")
    func severalRepositories() {
        let all = sections + [RepoSection(repo: docs, status: Samples.status([]))]
        #expect(
            ids(all) == [
                "repository|/work/apps/web", "staged|/work/apps/web", "staged|/work/apps/web|4 a.ts",
                "unstaged|/work/apps/web", "unstaged|/work/apps/web|4 b.ts", "unstaged|/work/apps/web|4 c.ts",
                "repository|/work/apps/api", "unstaged|/work/apps/api", "unstaged|/work/apps/api|4 x.ts",
                "unstaged|/work/apps/api|4 y.ts", "clean", "clean|/work/docs",
            ])
        #expect(ids(all).contains(ChangeRow.id(of: row(web, "a.ts", .staged)).replacingNewlines))
    }

    @Test("a folded group keeps its heading, and many clean repositories start folded")
    func folding() {
        var layout = ChangesLayout()
        layout.toggle(.unstaged, in: web.root)
        #expect(ids(sections, layout).filter { $0.contains("web") && $0.hasPrefix("unstaged") }.count == 1)
        layout.toggle(.unstaged, in: web.root)
        #expect(ids(sections, layout) == ids(sections))

        let clean = (0..<4).map { RepoSection(repo: Samples.repo("/work/\($0)"), status: Samples.status([])) }
        #expect(ids(clean) == ["nothing", "clean"])
        layout.toggleClean(count: 4)
        #expect(ids(clean, layout).count == 6)
        #expect(ids(Array(clean.prefix(3))).count == 5)
    }

    @Test("a folded repository keeps its heading, and one repository alone cannot be folded")
    func foldedRepository() {
        var layout = ChangesLayout()
        layout.toggleRepository(web.root)
        #expect(!layout.isRepositoryOpen(web.root))
        #expect(ids(sections, layout).filter { $0.contains("web") } == ["repository|/work/apps/web"])
        #expect(ids(sections, layout).count == 5)
        #expect(ids([sections[0]], layout) == ids([sections[0]]))
        layout.toggleRepository(web.root)
        #expect(ids(sections, layout) == ids(sections))
    }

    @Test("one repository has no heading, and says when it is clean, but not before it was read")
    func oneRepository() {
        #expect(ids([sections[1]]).first == "unstaged|/work/apps/api")
        let clean = RepoSection(repo: web, status: Samples.status([]))
        #expect(ChangeRow.rows([clean], layout: ChangesLayout()) == [.nothing(title: "Working tree clean")])
        #expect(ids([RepoSection(repo: web, status: nil)]).isEmpty)
        #expect(ids([]).isEmpty)
        let loading = [clean, RepoSection(repo: api, status: nil)]
        #expect(ids(loading) == ["clean", "clean|/work/apps/web", "clean|/work/apps/api"])
    }

    @Test("a repository in a merge says so")
    func operation() {
        let merging = RepoSection(repo: web, status: Samples.status([Samples.file("a.ts")], operation: .merge))
        let rows = ChangeRow.rows([merging, sections[1]], layout: ChangesLayout())
        #expect(rows.first == .repository(web, changeCount: 1, operation: merging.status?.op, isOpen: true))
        #expect(rows.contains(.repository(api, changeCount: 2, operation: nil, isOpen: true)))
    }
}

extension String {
    fileprivate var replacingNewlines: String { split(separator: "\n").joined(separator: "|") }
}
