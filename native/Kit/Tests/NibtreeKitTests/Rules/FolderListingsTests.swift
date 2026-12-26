import Testing

@testable import NibtreeKit

/// The cases of `folderListings.test.ts`.
@Suite("Folder listings")
struct FolderListingsTests {
    private func listing(
        _ names: [String], stamp: String? = nil, unchanged: Bool = false, truncated: Bool = false,
        error: String? = nil
    ) -> FolderListing {
        FolderListing(
            dirPath: "", stamp: stamp ?? "stamp-\(names.joined(separator: ","))", unchanged: unchanged,
            entries: names.map { DirEntry(name: $0, isDir: !$0.contains("."), ignored: false, isRepo: false) },
            truncated: truncated, error: error)
    }

    private func entry(_ path: String, isDir: Bool = false) -> TreeEntry {
        TreeEntry(name: FilePath.split(path).name, path: path, isDir: isDir)
    }

    private func openTree() -> FileTree {
        var tree = FileTree()
        tree.open(["/w", "/w/src"])
        return tree
    }

    private func answer(_ dirPaths: [String], _ listings: [FolderListing]) -> FolderAnswer {
        FolderAnswer(root: "/w", dirPaths: dirPaths, listings: listings)
    }

    @Test("groups folders by their workspace folder, once each, and drops the rest")
    func groups() {
        let groups = FolderListings.groups(["/w", "/w/src", "/v/a", "/w/src", "/elsewhere"]) { dirPath in
            dirPath.hasPrefix("/w") ? "/w" : dirPath.hasPrefix("/v") ? "/v" : nil
        }
        #expect(
            groups == [
                FolderListings.Group(root: "/w", dirPaths: ["/w", "/w/src"]),
                FolderListings.Group(root: "/v", dirPaths: ["/v/a"]),
            ])
    }

    @Test("sends stamps only for folders still held, inside the workspace folder")
    func known() {
        let group = FolderListings.Group(root: "/w", dirPaths: ["/w", "/w/src", "/w/gone", "/w/new"])
        let stamps = [PathKey("/w"): "s0", PathKey("/w/src"): "s1", PathKey("/w/gone"): "s2"]
        let children: [PathKey: [TreeEntry]] = [PathKey("/w"): [], PathKey("/w/src"): []]
        #expect(FolderListings.known(in: group, stamps: stamps, children: children) == ["": "s0", "src": "s1"])
    }

    /// A tree that takes answers, and what each step changed.
    private struct Reader {
        var tree: FileTree
        var stamps: [PathKey: String] = [:]

        mutating func take(_ answer: FolderAnswer, isCurrent: (String) -> Bool = { _ in true }) -> Bool {
            tree.apply([answer], stamps: &stamps, isCurrent: isCurrent)
        }
    }

    @Test("fills folders with absolute paths and remembers their stamps")
    func fills() {
        var reader = Reader(tree: openTree())
        let isChanged = reader.take(
            answer(["/w", "/w/src"], [listing(["src", "a.ts"]), listing(["b.ts"], truncated: true)]))
        #expect(isChanged)
        #expect(reader.tree.children[PathKey("/w")] == [entry("/w/src", isDir: true), entry("/w/a.ts")])
        #expect(reader.tree.children[PathKey("/w/src")] == [entry("/w/src/b.ts")])
        #expect(reader.tree.truncated == [PathKey("/w/src")])
        #expect(reader.stamps[PathKey("/w")] == "stamp-src,a.ts")
    }

    @Test("says that nothing changed, for an unchanged folder and for the same entries read again")
    func same() {
        var reader = Reader(tree: openTree())
        let first = reader.take(answer(["/w"], [listing(["a.ts"])]))
        let unchanged = reader.take(answer(["/w"], [listing([], stamp: "stamp-a.ts", unchanged: true)]))
        let again = reader.take(answer(["/w"], [listing(["a.ts"], stamp: "new")]))
        #expect([first, unchanged, again] == [true, false, false])
        #expect(reader.stamps[PathKey("/w")] == "new")
        #expect(reader.tree.children[PathKey("/w")] == [entry("/w/a.ts")])
    }

    @Test("forgets folders that went away, and tells why a workspace folder cannot be read")
    func errors() {
        var reader = Reader(tree: openTree())
        _ = reader.take(answer(["/w", "/w/src"], [listing(["src"]), listing(["b.ts"])]))
        let isGone = reader.take(answer(["/w/src"], [listing([], error: "No such file")]))
        #expect(isGone)
        #expect(reader.tree.children[PathKey("/w/src")] == nil)
        #expect(reader.tree.expanded == [PathKey("/w")])
        #expect(reader.stamps[PathKey("/w/src")] == nil)

        let root = PathKey("/w")
        _ = reader.take(FolderAnswer(root: "/w", dirPaths: ["/w"], error: "Folder does not exist"))
        #expect(reader.tree.rootErrors == [root: "Folder does not exist"])
        _ = reader.take(answer(["/w"], [listing(["src"])]))
        #expect(reader.tree.rootErrors.isEmpty)
        _ = reader.take(answer(["/w"], []))
        #expect(reader.tree.rootErrors == [root: "No answer"])
    }

    @Test("skips an answer that a newer request replaced")
    func outOfDate() {
        var reader = Reader(tree: openTree())
        let late = answer(["/w", "/w/src"], [listing(["old.ts"]), listing(["b.ts"])])
        let isChanged = reader.take(late) { $0 != "/w" }
        #expect(isChanged)
        #expect(reader.tree.children[PathKey("/w")] == nil)
        #expect(reader.tree.children[PathKey("/w/src")] == [entry("/w/src/b.ts")])
        #expect(reader.stamps[PathKey("/w")] == nil)
    }
}
