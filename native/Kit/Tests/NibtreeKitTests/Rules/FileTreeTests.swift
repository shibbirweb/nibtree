import Testing

@testable import NibtreeKit

/// `explorerTree.svelte.ts` without its calls.
@Suite("File tree")
struct FileTreeTests {
    private let folder = WorkspaceFolder(root: "/w", name: "w")

    /// The folder "/w" with src/lib/a.ts, src/b.ts and README.md, all read.
    private func tree() -> FileTree {
        var tree = FileTree()
        tree.open(["/w", "/w/src", "/w/src/lib"])
        tree.children[PathKey("/w")] = [
            TreeEntry(name: "src", path: "/w/src", isDir: true), TreeEntry(name: "README.md", path: "/w/README.md"),
        ]
        tree.children[PathKey("/w/src")] = [
            TreeEntry(name: "lib", path: "/w/src/lib", isDir: true), TreeEntry(name: "b.ts", path: "/w/src/b.ts"),
        ]
        tree.children[PathKey("/w/src/lib")] = [TreeEntry(name: "a.ts", path: "/w/src/lib/a.ts")]
        return tree
    }

    /// Every row, indented by two spaces for each level.
    private func rows(_ nodes: [FileNode], _ indent: String = "") -> [String] {
        nodes.flatMap { ["\(indent)\($0.label)"] + rows($0.children ?? [], indent + "  ") }
    }

    private func nodes(
        _ tree: FileTree, _ folders: [WorkspaceFolder], deleted: [String: [String]] = [:]
    ) -> [FileNode] {
        tree.nodes(folders: folders, repoRoots: [PathKey("/v")]) { Samples.keys(deleted[$0] ?? []) }
    }

    @Test("one folder shows what is in it, several a row for each")
    func roots() throws {
        let one = nodes(tree(), [folder])
        #expect(rows(one) == ["src", "  lib", "    a.ts", "  b.ts", "README.md"])
        #expect(one.last?.children == nil)
        let two = nodes(tree(), [folder, WorkspaceFolder(root: "/v", name: "v")])
        #expect(rows(two) == ["w", "  src", "    lib", "      a.ts", "    b.ts", "  README.md", "v"])
        let last = try #require(two.last)
        #expect(last.entry.isRepo && last.entry.isFolderRoot)
        #expect(last.children?.isEmpty == true)
        #expect(rows(nodes(tree(), [])).isEmpty)
    }

    @Test("deleted files stand where they were: folders first, then by name without case")
    func deleted() {
        let gone = ["/w": ["/w/license", "/w/Zebra.md", "/w/README.md"], "/w/src": ["/w/src/A.ts"]]
        let shown = nodes(tree(), [folder], deleted: gone)
        #expect(rows(shown) == ["src", "  lib", "    a.ts", "  A.ts", "  b.ts", "license", "README.md", "Zebra.md"])
        #expect(shown.map(\.entry.deleted) == [false, true, false, true])
    }

    @Test("sorts by UTF-16 units as the current app: an emoji comes before a letter of the last planes")
    func order() {
        let gone = ["/w": ["/w/\u{FF21}", "/w/\u{1F33F}", "/w/é", "/w/z"]]
        let names = nodes(tree(), [folder], deleted: gone).map(\.label)
        #expect(names == ["src", "README.md", "z", "é", "\u{1F33F}", "\u{FF21}"])
    }

    @Test("closing a folder drops all below it, and a workspace folder keeps its own listing")
    func closes() {
        var tree = tree()
        let none = tree.setExpanded(["/w", "/w/src/lib"], roots: ["/w"])
        #expect(none.isEmpty)
        #expect(tree.expanded == [PathKey("/w")])
        #expect(Set(tree.children.keys) == [PathKey("/w")])
        let opened = tree.setExpanded(["/w", "/w/src"], roots: ["/w"])
        #expect(opened == ["/w/src"])
        #expect(tree.unreadFolders(roots: ["/w"]) == ["/w/src"])
        tree.collapse("/w", roots: ["/w", "/v"])
        #expect(tree.expanded.isEmpty)
        #expect(Set(tree.children.keys) == [PathKey("/w")])
    }

    @Test("Collapse All closes the workspace folders too when there are several")
    func collapseAll() {
        var one = tree()
        one.collapseAll(roots: ["/w"])
        #expect(one.expanded == [PathKey("/w")])
        #expect(Set(one.children.keys) == [PathKey("/w")])
        var two = tree()
        two.collapseAll(roots: ["/w", "/v"])
        #expect(two.expanded.isEmpty)
        #expect(two.shownFolders(roots: ["/w", "/v"]) == ["/w"])
    }

    @Test("a name that begins like a folder is not in it")
    func neighbors() {
        var tree = tree()
        tree.open(["/w/src-old"])
        tree.children[PathKey("/w/src-old")] = []
        tree.forget(["/w/src"])
        #expect(tree.expanded == [PathKey("/w"), PathKey("/w/src-old")])
        #expect(tree.children.count == 2)
        tree.keep(roots: ["/w/src-old"])
        #expect(tree.expanded == [PathKey("/w/src-old")])
        #expect(tree.children.count == 1)
    }

    @Test("open folders follow a rename and are read again")
    func moves() {
        var tree = tree()
        let reopened = tree.apply([WorkspacePaths.Move(from: "/w/src", to: "/w/new é")])
        #expect(Set(reopened) == ["/w/new é", "/w/new é/lib"])
        #expect(tree.expanded == [PathKey("/w"), PathKey("/w/new é"), PathKey("/w/new é/lib")])
        #expect(tree.unreadFolders(roots: ["/w"]) == ["/w/new é", "/w/new é/lib"])
    }

    @Test("two names that differ only in how é is written are two files")
    func spellings() {
        let (composed, decomposed) = ("/w/caf\u{E9}", "/w/cafe\u{301}")
        #expect(composed == decomposed)
        #expect(PathKey(composed) != PathKey(decomposed))
        #expect(Set([PathKey(composed), PathKey(decomposed)]).count == 2)
        #expect(
            TreeEntry(name: "caf\u{E9}", path: composed) != TreeEntry(name: "cafe\u{301}", path: decomposed))
        var tree = FileTree()
        tree.open(["/w", composed])
        tree.children[PathKey("/w")] = [composed, decomposed].map { path in
            TreeEntry(name: FilePath.split(path).name, path: path, isDir: true)
        }
        tree.children[PathKey(composed)] = [TreeEntry(name: "a", path: "\(composed)/a")]
        let shown = nodes(tree, [folder])
        #expect(shown.map { $0.children?.count } == [1, 0])
    }
}
