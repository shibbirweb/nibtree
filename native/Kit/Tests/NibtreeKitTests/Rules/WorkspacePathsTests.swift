import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/workspacePaths.test.ts`, without those of Windows: this app is for macOS.
@Suite("Workspace paths")
struct WorkspacePathsTests {
    private let work = Samples.repo("/work")
    private let web = Samples.repo("/work/apps/web", relativePath: "apps/web")
    private let webhooks = Samples.repo("/work/apps/webhooks", relativePath: "apps/webhooks")
    private var repos: [RepoInfo] { [work, web, webhooks] }

    @Test("joins without doubling slashes")
    func joins() {
        #expect(WorkspacePaths.join("/work", "a/b") == "/work/a/b")
        #expect(WorkspacePaths.join("/", "a") == "/a")
        #expect(WorkspacePaths.join("/work", "") == "/work")
    }

    @Test("picks the deepest repository and respects folder boundaries")
    func deepest() {
        #expect(WorkspacePaths.repository(for: "/work/apps/web/src/a.ts", in: repos) == web)
        #expect(WorkspacePaths.repository(for: "/work/apps/webhooks/x.ts", in: repos) == webhooks)
        #expect(WorkspacePaths.repository(for: "/work/README.md", in: repos) == work)
        #expect(WorkspacePaths.repository(for: "/elsewhere/file", in: repos) == nil)
        #expect(WorkspacePaths.repository(for: "/work/apps/web/a.ts", in: repos.reversed()) == web)
    }

    @Test("maps workspace paths into repositories")
    func intoRepositories() {
        let file = WorkspacePaths.locate("apps/web/src/a.ts", inFolder: "/work", repos)
        #expect(file == WorkspacePaths.Location(repository: web, path: "src/a.ts"))
        #expect(WorkspacePaths.locate("README.md", inFolder: "/work", repos)?.path == "README.md")
        #expect(WorkspacePaths.locate("notes.txt", inFolder: "/plain", []) == nil)
    }

    @Test("maps repository paths back, including an enclosing repository")
    func intoFolder() {
        let nested = WorkspacePaths.inFolder("/work", repoRoot: "/work/apps/web", path: "src/a.ts")
        #expect(nested == "apps/web/src/a.ts")
        // The workspace is a subfolder of a bigger repository.
        let enclosing = WorkspacePaths.inFolder("/big/services", repoRoot: "/big", path: "services/api/main.go")
        #expect(enclosing == "api/main.go")
        #expect(WorkspacePaths.inFolder("/big/services", repoRoot: "/big", path: "docs/readme.md") == nil)
    }

    @Test("finds the workspace folder of a file, preferring the deepest")
    func folders() {
        let folders = [
            WorkspaceFolder(root: "/work", name: "work"), WorkspaceFolder(root: "/work/apps/api", name: "api"),
            WorkspaceFolder(root: "/other", name: "other"),
        ]
        #expect(WorkspacePaths.folder(for: "/work/apps/api/main.go", in: folders)?.name == "api")
        #expect(WorkspacePaths.folder(for: "/work/README.md", in: folders)?.name == "work")
        #expect(WorkspacePaths.folder(for: "/other/x", in: folders)?.name == "other")
        #expect(WorkspacePaths.folder(for: "/elsewhere/x", in: folders) == nil)
    }

    @Test("locates absolute paths, a repository's own root too")
    func locates() {
        let file = WorkspacePaths.locate("/work/apps/web/src/a.ts", in: repos)
        #expect(file == WorkspacePaths.Location(repository: web, path: "src/a.ts"))
        #expect(WorkspacePaths.locate("/nowhere/a.ts", in: repos) == nil)
        #expect(WorkspacePaths.locate("/work/apps/web", in: repos)?.path == "")
        #expect(WorkspacePaths.locate("/a.ts", in: [Samples.repo("/")])?.path == "a.ts")
    }

    private let moves = [
        WorkspacePaths.Move(from: "/work/app/src/cart.ts", to: "/work/app/src/basket.ts"),
        WorkspacePaths.Move(from: "/work/app/lib", to: "/work/app/src/lib"),
    ]

    @Test("follows a renamed file and everything inside a moved folder")
    func moved() {
        #expect(WorkspacePaths.moved("/work/app/src/cart.ts", by: moves) == "/work/app/src/basket.ts")
        #expect(WorkspacePaths.moved("/work/app/lib", by: moves) == "/work/app/src/lib")
        #expect(WorkspacePaths.moved("/work/app/lib/deep/a.ts", by: moves) == "/work/app/src/lib/deep/a.ts")
    }

    @Test("leaves other paths alone, also ones that only share a prefix")
    func notMoved() {
        for path in ["/work/app/library/a.ts", "/work/app/src/cart.tsx"] {
            #expect(WorkspacePaths.moved(path, by: moves) == path)
        }
        #expect(WorkspacePaths.moved("/work/app/README.md", by: []) == "/work/app/README.md")
    }

    @Test("keeps the entries themselves and what lies inside them")
    func under() {
        let paths = ["/w/a/x.ts", "/w/a", "/w/ab/y.ts", "/w/b.ts"]
        #expect(WorkspacePaths.paths(paths, under: ["/w/a"]) == ["/w/a/x.ts", "/w/a"])
        #expect(WorkspacePaths.paths(paths, under: ["/w/b.ts", "/w/ab"]) == ["/w/ab/y.ts", "/w/b.ts"])
        #expect(WorkspacePaths.paths(paths, under: []) == [])
    }

    @Test("compares bytes: letter case, two spellings of an accent, and an accent after a slash")
    func bytes() {
        #expect(!WorkspacePaths.isSame("/Work/Shop", "/work/shop"))
        #expect(WorkspacePaths.locate("/work/shop/a.ts", in: [Samples.repo("/Work/Shop")]) == nil)
        #expect(!WorkspacePaths.isInside("/caf\u{e9}", "/cafe\u{301}/a"))
        let odd = "/work/\u{301}a.txt"
        #expect(WorkspacePaths.isInside("/work", odd))
        #expect(Array(WorkspacePaths.relative(to: "/work", odd).unicodeScalars) == ["\u{301}", "a", ".", "t", "x", "t"])
    }
}
