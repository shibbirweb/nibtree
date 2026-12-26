import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `tabSession.test.ts`, without the texts that were not saved (part 17).
@Suite("Tab sessions")
struct TabSessionTests {
    private typealias Tab = TabSession.Tab
    private typealias Group = TabSession.Group

    private static let left = Group(
        tabs: [
            Tab(path: "/w/a.ts", isPinned: true, position: TabPosition(line: 4, column: 2, topLine: 1.5)),
            Tab(path: "/w/b.ts", isPreview: true),
        ], active: "/w/b.ts")
    private static let right = Group(tabs: [Tab(path: "/w/c.ts")], active: "/w/c.ts")
    private static let below = Group(tabs: [Tab(path: "/w/d.ts")], active: "/w/d.ts")
    /// 0 on the left; 1 above 2 on the right.
    private static let grid = GroupLayout.split(
        .right, ratio: 0.4, .group(0), .split(.down, ratio: 0.5, .group(1), .group(2)))
    private static let split = TabSession([left, right, below], layout: grid, focused: 2)

    private func read(_ json: String) throws -> TabSession? {
        TabSession(reading: try CoreJSON.decode(JSONValue.self, from: Data(json.utf8)))
    }

    private func paths(_ session: TabSession?) -> [[String]] {
        session?.groups.map { $0.tabs.map(\.path) } ?? []
    }

    @Test("takes absolute paths and texts without a file")
    func savable() {
        #expect(TabSession.isSavable("/w/a.ts"))
        #expect(TabSession.isSavable("untitled:k3j2x9"))
        let long = "/" + String(repeating: "x", count: 5000)
        for path in ["a.ts", "commit:abcd@/w", "terminal:3", "/", "/w/a\0b", long] {
            #expect(!TabSession.isSavable(path), "\(path.prefix(20))")
        }
    }

    @Test("keeps whole lines and a rounded top line, and caps what is too large")
    func positions() {
        let read = { (fields: [String: JSONValue]) in TabPosition(reading: .object(fields)) }
        #expect(
            read(["line": .number(3.7), "column": .number(2), "topLine": .number(1.234)])
                == TabPosition(line: 3, column: 2, topLine: 1.23))
        #expect(read(["column": .number(2)]) == nil)
        #expect(read(["line": .number(-1)]) == nil)
        #expect(TabPosition(reading: .string("3:4")) == nil)
        #expect(
            read(["line": .number(20), "column": .string("x"), "topLine": .number(-3)])
                == TabPosition(line: 20, column: 0, topLine: 15))
        #expect(read(["line": .number(1e20), "topLine": .number(0)])?.line == 10_000_000)
    }

    @Test("reads what it writes, also with several groups")
    func roundTrip() {
        for session in [TabSession([Self.left]), Self.split] {
            #expect(TabSession(reading: session.json) == session)
        }
        #expect(Self.split.groups == [Self.left, Self.right, Self.below])
        #expect(Self.split.layout == Self.grid)
        #expect(Self.split.focused == 2)
    }

    @Test("drops tabs that cannot be, and an active one that is not there")
    func reading() throws {
        let session = try read(
            """
            {"tabs": [{"path": "/w/a.ts", "preview": "yes"}, {"path": "/w/a.ts"}, {"path": "rel.ts"}, null, 7,
             {"path": "/w/c.ts", "pinned": true}], "active": "/w/missing.ts"}
            """)
        #expect(session == TabSession([Group(tabs: [Tab(path: "/w/a.ts"), Tab(path: "/w/c.ts", isPinned: true)])]))
        for json in [#"{"tabs": []}"#, #"{"tabs": "a"}"#, "[]", "null"] {
            #expect(try read(json) == nil, "\(json)")
        }
        let many = JSONValue.array((0..<60).map { .object(["path": .string("/w/\($0).ts")]) })
        #expect(TabSession(reading: .object(["tabs": many]))?.paths.count == TabSession.mostTabs)
    }

    @Test("a group without tabs gives its room away; a layout that does not fit is a row")
    func groups() {
        let trimmed = TabSession([Self.left, Group(), Self.below], layout: Self.grid, focused: 2)
        #expect(trimmed.groups == [Self.left, Self.below])
        #expect(trimmed.layout == .split(.right, ratio: 0.4, .group(0), .group(1)))
        #expect(trimmed.focused == 1)
        guard case .object(var data) = Self.split.json else {
            Issue.record("No object")
            return
        }
        data["layout"] = .string("nonsense")
        data["focused"] = .string("yes")
        let row = TabSession(reading: .object(data))
        #expect(row?.groups == Self.split.groups)
        #expect(row?.layout == .row([0, 1, 2]))
        #expect(row?.focused == 0)
        let lone = TabSession([Group(), Self.right], layout: .row([0, 1]), focused: 1)
        #expect(lone == TabSession([Self.right]))
    }

    @Test("a layout holds each group once")
    func layouts() {
        #expect(GroupLayout(reading: Self.grid.json, count: 3) == Self.grid)
        #expect(GroupLayout(reading: Self.grid.json, count: 2) == nil)
        #expect(GroupLayout(reading: GroupLayout.split(.down, ratio: 0.5, .group(0), .group(0)).json, count: 1) == nil)
        let sideways = JSONValue.object([
            "kind": .string("split"), "direction": .string("sideways"), "first": GroupLayout.group(0).json,
            "second": GroupLayout.group(1).json,
        ])
        #expect(GroupLayout(reading: sideways, count: 2) == nil)
        #expect(GroupLayout.row([]) == .group(0))
        #expect(Self.grid.renamed { $0 + 10 }.groupIds == [10, 11, 12])
    }

    @Test("keeps the files that are there and in the workspace; without the active one the first shows")
    func restorable() {
        let session = TabSession([Self.left])
        let left = session.restorable(exists: [true, false]) { _ in true }
        #expect(left.paths == ["/w/a.ts"])
        #expect(left.groups[0].active == "/w/a.ts")
        #expect(session.restorable(exists: [true, true]) { $0 != "/w/a.ts" }.paths == ["/w/b.ts"])
        #expect(session.restorable(exists: []) { _ in true }.isEmpty)
        #expect(paths(Self.split.restorable(exists: [true, true, false, true]) { _ in true }) == [
            ["/w/a.ts", "/w/b.ts"], ["/w/d.ts"],
        ])
        #expect(paths(Self.split.restorable(exists: [false, false, true, false]) { _ in true }) == [["/w/c.ts"]])
    }

    @Test("shows several groups as one, with the tab of the focused one")
    func merged() {
        #expect(Self.split.merged.tabs.map(\.path) == ["/w/a.ts", "/w/b.ts", "/w/c.ts", "/w/d.ts"])
        #expect(Self.split.merged.active == "/w/d.ts")
        #expect(TabSession([Self.right, Self.right], focused: 1).merged == Self.right)
    }

    @Test("saves file tabs with their places, never another kind")
    func saving() {
        var open = EditorGroups()
        open.open("/w/a.ts", in: 0, pin: true)
        open.open("terminal:1", in: 0, pin: true)
        open.open("/w/b.ts", in: 0, pin: false)
        open.open("terminal:1", in: 0, pin: true)
        let position = TabPosition(line: 1, column: 0, topLine: 0)
        let saved = TabSession(of: open, positions: [PathKey("/w/a.ts"): position]) { TabKind.isFile($0) }
        #expect(
            saved == TabSession([
                Group(tabs: [Tab(path: "/w/a.ts", position: position), Tab(path: "/w/b.ts", isPreview: true)])
            ]))
        for index in 0..<60 {
            open.open("/w/\(index).ts", in: 0, pin: true)
        }
        #expect(TabSession(of: open, positions: [:]) { TabKind.isFile($0) }.paths.count == TabSession.mostTabs)
    }
}

@Suite("Tabs of the workspaces")
struct OpenTabsTests {
    private let session = TabSession([TabSession.Group(tabs: [TabSession.Tab(path: "/w/a.ts")], active: "/w/a.ts")])

    private func file(_ workspaceIds: [String]) -> JSONValue {
        .object(Dictionary(uniqueKeysWithValues: workspaceIds.map { ($0, session.json) }))
    }

    @Test("keeps what can be read, and 30 workspaces at most")
    func reading() {
        #expect(OpenTabs(reading: .object(["/w": session.json, "": session.json, "/y": .string("x")])).order == ["/w"])
        #expect(OpenTabs(reading: .texts(["/w"])).order.isEmpty)
        #expect(OpenTabs(reading: nil).json == .object([:]))
        let many = OpenTabs(reading: file((10..<45).map { "/w\($0)" }))
        #expect(many.order.count == OpenTabs.mostWorkspaces)
        #expect(many.order.first == "/w15")
    }

    @Test("the workspace saved last is the last to go")
    func saving() {
        var open = OpenTabs(reading: file(["/a", "/b"]))
        open.save(session, for: "/a")
        #expect(open.order == ["/b", "/a"])
        open.save(TabSession(), for: "/b")
        #expect(open.order == ["/a"])
        #expect(open["/b"] == nil)
        for index in 0..<OpenTabs.mostWorkspaces {
            open.save(session, for: "/new\(index)")
        }
        #expect(open.order.count == OpenTabs.mostWorkspaces)
        #expect(open["/a"] == nil)
        #expect(open["/new0"] == session)
    }

    @Test("the order outlives reading the file again")
    func order() {
        var open = OpenTabs(reading: file(["/a", "/b"]))
        open.save(session, for: "/a")
        var again = OpenTabs(reading: file(["/0", "/a", "/b"]))
        again.keepOrder(of: open)
        #expect(again.order == ["/b", "/a", "/0"])
        again.save(TabSession(), for: "/a")
        again.keepOrder(of: open)
        #expect(again.order == ["/b", "/0"])
    }

    // MARK: Texts that were kept (`sessionWithKept`)

    private static let untitled = "untitled:k3j2x9"

    private func saved(_ paths: [String], active: String?) -> TabSession.Group {
        TabSession.Group(tabs: paths.map { TabSession.Tab(path: $0) }, active: active)
    }

    @Test("kept texts join the session, and come back alone when tabs do not reopen")
    func withKept() {
        let session = TabSession([saved(["/w/a.ts", "/w/b.ts"], active: "/w/b.ts")])
        let all = TabSession.withKept(session, ["/w/b.ts", Self.untitled], reopensAll: true)
        #expect(all?.paths == ["/w/a.ts", "/w/b.ts", Self.untitled])
        #expect(all?.groups[0].active == "/w/b.ts")
        let kept = TabSession.withKept(session, [Self.untitled], reopensAll: false)
        #expect(kept?.paths == [Self.untitled])
        #expect(kept?.groups[0].active == Self.untitled)
        #expect(TabSession.withKept(session, [], reopensAll: false) == nil)
        #expect(TabSession.withKept(nil, [], reopensAll: true) == nil)
        #expect(TabSession.withKept(nil, ["/w/c.ts"], reopensAll: true)?.paths == ["/w/c.ts"])
        let split = TabSession(
            [saved(["/w/a.ts"], active: nil), saved(["/w/r.ts"], active: "/w/r.ts")], layout: .row([0, 1]),
            focused: 1)
        let both = TabSession.withKept(split, [Self.untitled], reopensAll: true)
        #expect(both?.groups.map { $0.tabs.map(\.path) } == [["/w/a.ts", Self.untitled], ["/w/r.ts"]])
        #expect(both?.focused == 1)
    }
}
