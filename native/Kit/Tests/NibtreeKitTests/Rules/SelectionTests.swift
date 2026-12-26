import Testing

@testable import NibtreeKit

/// The cases of `selection.test.ts`.
@Suite("Selection in the Files panel")
struct SelectionTests {
    private let order = Samples.keys(["/w/src", "/w/src/a.ts", "/w/src/b.ts", "/w/src/c.ts", "/w/README.md"])

    private func only(_ path: String) -> TreeSelection { .only(PathKey(path)) }

    private func shown(_ selection: TreeSelection) -> [String] { selection.shown(in: order).map(\.path) }

    @Test("a plain click selects one row")
    func single() {
        let selection = only("/w/src/a.ts")
        #expect(shown(selection) == ["/w/src/a.ts"])
        #expect(selection.anchor == PathKey("/w/src/a.ts"))
        #expect(TreeSelection.only(nil) == TreeSelection.none)
    }

    @Test("Cmd+click adds and takes away a row and starts the next range there")
    func toggles() {
        var selection = only("/w/src/a.ts").toggled(PathKey("/w/src/c.ts"))
        #expect(shown(selection) == ["/w/src/a.ts", "/w/src/c.ts"])
        #expect(selection.anchor == PathKey("/w/src/c.ts"))
        selection = selection.toggled(PathKey("/w/src/a.ts"))
        #expect(shown(selection) == ["/w/src/c.ts"])
    }

    @Test("Shift+click selects from the anchor, in either direction")
    func ranges() {
        var selection = only("/w/src/a.ts").range(to: PathKey("/w/src/c.ts"), in: order)
        #expect(shown(selection) == ["/w/src/a.ts", "/w/src/b.ts", "/w/src/c.ts"])
        selection = selection.range(to: PathKey("/w/src"), in: order)
        #expect(shown(selection) == ["/w/src", "/w/src/a.ts"])
        #expect(selection.anchor == PathKey("/w/src/a.ts"))
        #expect(selection.focus == PathKey("/w/src"))
        let toggled = only("/w/src").toggled(PathKey("/w/src/c.ts")).range(to: PathKey("/w/README.md"), in: order)
        #expect(shown(toggled) == ["/w/src/c.ts", "/w/README.md"])
    }

    @Test("without the anchor only the clicked row is selected, and a hidden row changes nothing")
    func lostAnchor() {
        #expect(shown(only("/w/gone.ts").range(to: PathKey("/w/src/b.ts"), in: order)) == ["/w/src/b.ts"])
        let selection = only("/w/src/a.ts")
        #expect(selection.range(to: PathKey("/w/hidden.ts"), in: order) == selection)
    }

    @Test("several new rows at once")
    func several() {
        let selection = TreeSelection.all(Samples.keys(["/w/src/a.ts", "/w/src/b.ts"]))
        #expect(shown(selection) == ["/w/src/a.ts", "/w/src/b.ts"])
        #expect(selection.focus == PathKey("/w/src/b.ts"))
        #expect(TreeSelection.all([]) == TreeSelection.none)
    }

    @Test("Shift+Down and Shift+Up grow and shrink the range, and stop at both ends")
    func extends() {
        var selection = only("/w/src/b.ts").extended(by: 1, in: order).extended(by: 1, in: order)
        #expect(shown(selection) == ["/w/src/b.ts", "/w/src/c.ts", "/w/README.md"])
        selection = selection.extended(by: 1, in: order)
        #expect(selection.focus == PathKey("/w/README.md"))
        for _ in 0..<3 {
            selection = selection.extended(by: -1, in: order)
        }
        #expect(shown(selection) == ["/w/src/a.ts", "/w/src/b.ts"])
        #expect(TreeSelection.none.extended(by: 1, in: order).focus == PathKey("/w/src"))
        #expect(TreeSelection.none.extended(by: -1, in: order).focus == PathKey("/w/README.md"))
        #expect(TreeSelection.none.extended(by: 1, in: []) == TreeSelection.none)
    }

    @Test("follows renamed and moved rows")
    func moves() {
        let selection = only("/w/src").range(to: PathKey("/w/src/a.ts"), in: order)
            .following([WorkspacePaths.Move(from: "/w/src", to: "/w/lib")])
        #expect(selection.paths == Set(Samples.keys(["/w/lib", "/w/lib/a.ts"])))
        #expect(selection.anchor == PathKey("/w/lib"))
        #expect(selection.focus == PathKey("/w/lib/a.ts"))
        #expect(TreeSelection.none.following([]).focus == nil)
    }

    // MARK: Folders and what is in them

    /// Paths with awkward shapes: names that begin alike, a slash at the end, "/", "" and repeats.
    private func randomPaths(_ numbers: inout SeededNumbers, _ count: Int) -> [PathKey] {
        let parts = ["a", "b", "ab", "a b", "a.b"]
        let odd = ["", "/", "/w/", "/w/a/", "/w//a"]
        return (0..<count).map { _ in
            if numbers.next(below: 12) == 0 {
                return PathKey(odd[numbers.next(below: odd.count)])
            }
            let depth = 1 + numbers.next(below: 4)
            let names = (0..<depth).map { _ in parts[numbers.next(below: parts.count)] }
            return PathKey("/w/\(names.joined(separator: "/"))")
        }
    }

    /// Compares every path with every other one.
    private func plainTopLevel(_ paths: [PathKey]) -> [PathKey] {
        paths.filter { path in !paths.contains { $0 != path && WorkspacePaths.isInside($0.path, path.path) } }
    }

    private func plainRowAfter(_ rows: [PathKey], _ removed: [PathKey]) -> PathKey? {
        let isGone = rows.map { row in removed.contains { WorkspacePaths.isInside($0.path, row.path) } }
        guard let last = isGone.lastIndex(of: true) else {
            return nil
        }
        let next = (last + 1..<rows.count).first { !isGone[$0] } ?? (0..<last).last { !isGone[$0] }
        return next.map { rows[$0] }
    }

    @Test("a folder takes along what is in it")
    func topLevel() {
        let paths = Samples.keys(["/w/src", "/w/src/a.ts", "/w/srcx.ts", "/w/README.md"])
        #expect(TreeSelection.topLevel(paths) == Samples.keys(["/w/src", "/w/srcx.ts", "/w/README.md"]))
        for seed in 1...400 {
            var numbers = SeededNumbers(seed)
            let paths = randomPaths(&numbers, 1 + seed % 30)
            #expect(TreeSelection.topLevel(paths) == plainTopLevel(paths), "seed \(seed)")
        }
    }

    @Test("thousands of paths take no pass over each pair")
    func manyPaths() {
        let paths = (0..<5000).map { PathKey("/w/src/d\($0 % 20)/e\($0 % 25)/file\($0).ts") }
        let folders = paths.prefix(50).map { PathKey(FilePath.parent(of: $0.path)) }
        let known = Set(folders)
        let expected = paths.filter { !known.contains(PathKey(FilePath.parent(of: $0.path))) } + folders
        let began = ContinuousClock.now
        #expect(TreeSelection.topLevel(paths + folders) == expected)
        // Generous, for a busy machine: comparing each pair takes far longer.
        #expect(ContinuousClock.now - began < .seconds(10))
    }

    @Test("after a removal the next row below is selected, else the nearest above")
    func afterRemoval() {
        let next = { (removed: [String]) in
            TreeSelection.rowAfterRemoval(of: Samples.keys(removed), in: order)?.path
        }
        #expect(next(["/w/src/b.ts"]) == "/w/src/c.ts")
        #expect(next(["/w/README.md"]) == "/w/src/c.ts")
        #expect(next(["/w/src"]) == "/w/README.md")
        #expect(next(["/w/src", "/w/README.md"]) == nil)
        #expect(next(["/w/other.ts"]) == nil)
        for seed in 1...400 {
            var numbers = SeededNumbers(seed)
            let rows = randomPaths(&numbers, 1 + seed % 30)
            let removed = randomPaths(&numbers, seed % 6)
            let next = TreeSelection.rowAfterRemoval(of: removed, in: rows)
            #expect(next == plainRowAfter(rows, removed), "seed \(seed)")
        }
    }
}
