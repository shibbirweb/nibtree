import Testing

@testable import NibtreeKit

/// The cases of `src/lib/navBar/navBarModel.test.ts`.
@Suite("Navigation Bar rules")
struct NavBarModelTests {
    private static let shop = WorkspaceFolder(root: "/w/shop", name: "shop")
    private static let docs = WorkspaceFolder(root: "/w/docs", name: "docs")
    private static let repos = ["/w/shop", "/w/shop/vendor/lib"]

    private func crumbs(
        _ path: String?, _ folders: [WorkspaceFolder] = [shop], isDirectory: Bool = false
    ) -> [FileCrumb] {
        FileCrumb.all(
            of: path, isDirectory: isDirectory, in: folders, workspaceName: "both", repoRoots: Self.repos)
    }

    private func words(_ crumbs: [FileCrumb]) -> [String] { crumbs.map { "\($0.kind):\($0.path)" } }

    @Test("the crumbs lead to a file, to a folder when asked, or to the first folder")
    func paths() {
        #expect(
            words(crumbs("/w/shop/src/cart.ts"))
                == ["folder:/w/shop", "directory:/w/shop/src", "file:/w/shop/src/cart.ts"])
        let nested = crumbs("/w/shop/vendor/lib", isDirectory: true)
        #expect(words(nested) == ["folder:/w/shop", "directory:/w/shop/vendor", "directory:/w/shop/vendor/lib"])
        #expect(nested.map(\.isRepository) == [true, false, true])
        #expect(
            words(crumbs("/w/docs/guide.md", [Self.shop, Self.docs]))
                == ["workspace:", "folder:/w/docs", "file:/w/docs/guide.md"])
        #expect(words(crumbs(nil)) == ["folder:/w/shop"])
        #expect(words(crumbs("/elsewhere/a.ts")) == ["folder:/w/shop"])
        #expect(crumbs("/w/a.ts", []).isEmpty)
    }

    @Test("a file lists its folder with itself selected, a folder what it holds with the next crumb")
    func lists() {
        let crumbs = crumbs("/w/shop/src/cart.ts")
        #expect([0, 1, 2].map { crumbs.listedIndex(of: $0) } == [0, 1, 1])
        #expect(crumbs.selectedPath(at: 0) == "/w/shop/src")
        #expect(crumbs.selectedPath(at: 1) == "/w/shop/src/cart.ts")
        #expect(crumbs.selectedPath(at: 2) == "/w/shop/src/cart.ts")
        #expect(self.crumbs("/w/shop/src", isDirectory: true).selectedPath(at: 1) == nil)
        #expect(crumbs.openingIndex == 1)
        #expect(self.crumbs(nil).openingIndex == 0)
        #expect([FileCrumb]().openingIndex == 0)
        #expect([2, 1, 0].map { crumbs.previousIndex(of: $0) } == [0, 0, 0])
    }

    @Test("going into an entry replaces what came after the folder")
    func entering() {
        let crumbs = crumbs("/w/shop/src/cart.ts")
        let (lib, file) = (
            DirEntry(name: "lib", isDir: true, ignored: false, isRepo: false),
            DirEntry(name: "README.md", isDir: false, ignored: false, isRepo: false)
        )
        let inSource = crumbs.entering(NavItem.all(in: "/w/shop/src", [lib])[0], at: 2)
        #expect(words(inSource) == ["folder:/w/shop", "directory:/w/shop/src", "directory:/w/shop/src/lib"])
        let atTop = crumbs.entering(NavItem.all(in: "/w/shop", [lib])[0], at: 0)
        #expect(words(atTop) == ["folder:/w/shop", "directory:/w/shop/lib"])
        let toFile = atTop.entering(NavItem.all(in: "/w/shop/lib", [file])[0], at: 1)
        #expect(words(toFile).last == "file:/w/shop/lib/README.md")
        let folders = [Self.shop, Self.docs]
        let items = NavItem.all(folders, repoRoots: Self.repos)
        #expect(items.map(\.isRepository) == [true, false])
        #expect(
            words(self.crumbs("/w/shop/a.ts", folders).entering(items[1], at: 0)) == ["workspace:", "folder:/w/docs"])
    }

    @Test("a query keeps the names with its letters, the best first, and marks them")
    func rows() {
        let items = NavItem.all(in: "/w", Samples.entries("src/", "scripts/", "README.md", "server.ts"))
        let all = NavRow.rows(items, query: " ")
        #expect(all.map(\.item.name) == ["src", "scripts", "README.md", "server.ts"])
        #expect(all[0].name.ranges.isEmpty)
        let found = NavRow.rows(items, query: "sr")
        #expect(found.map(\.item.name) == ["src", "scripts", "server.ts"])
        #expect(found[0].name.ranges == [0..<2])
        #expect(NavRow.rows(items, query: "zz").isEmpty)
        #expect(NavRow.index(of: "/w/README.md", in: all) == 2)
        #expect(NavRow.index(of: "/w/gone", in: all) == 0)
        #expect(NavRow.index(of: nil, in: all) == 0)
    }

    @Test("an emoji before the match counts as the screen counts")
    func emoji() {
        let items = NavItem.all(in: "/w", Samples.entries("\u{1F333} tree.md", "ملف.txt"))
        #expect(NavRow.rows(items, query: "tree")[0].name.ranges == [3..<7])
        #expect(NavRow.rows(items, query: "ملف").map(\.item.path) == ["/w/ملف.txt"])
    }
}
