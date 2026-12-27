import Testing

@testable import NibtreeKit

/// The cases of `recentFilesModel.test.ts`.
@Suite("Rows of Recent Files")
struct RecentFilesModelTests {
    private let folders = [WorkspaceFolder(root: "/w", name: "w")]
    private let files = [
        RecentFile(filePath: "/w/src/app.ts", isEdited: false), RecentFile(filePath: "/w/src/cart.ts", isEdited: true),
        RecentFile(filePath: "/w/README.md", isEdited: false),
        RecentFile(filePath: "/elsewhere/other.ts", isEdited: true),
    ]

    private func rows(_ query: String = "", editedOnly: Bool = false) -> [SearchRow] {
        RecentFileRows.rows(files, in: folders, query: query, editedOnly: editedOnly)
    }

    @Test("the workspace's files in their order, or only the edited ones")
    func order() {
        #expect(rows().map(\.path) == ["/w/src/app.ts", "/w/src/cart.ts", "/w/README.md"])
        #expect(rows()[1].folder == MarkedText("src"))
        #expect(rows(editedOnly: true).map(\.path) == ["/w/src/cart.ts"])
    }

    @Test("typing filters, and the order stays")
    func filter() {
        #expect(rows("src").map(\.path) == ["/w/src/app.ts", "/w/src/cart.ts"])
        #expect(rows("src").first?.folder.ranges == [0..<3])
        #expect(rows("zzz").isEmpty)
        let both = folders + [WorkspaceFolder(root: "/elsewhere", name: "elsewhere")]
        let all = RecentFileRows.rows(files, in: both, query: "", editedOnly: false)
        #expect(all.last?.folder.text == "elsewhere")
    }

    @Test("starts on the file before the one on the screen")
    func start() {
        #expect(RecentFileRows.start(rows(), shown: "/w/src/app.ts", query: "")?.path == "/w/src/cart.ts")
        #expect(RecentFileRows.start(rows(), shown: nil, query: "")?.path == "/w/src/app.ts")
        #expect(RecentFileRows.start(rows("app"), shown: "/w/src/app.ts", query: "app")?.path == "/w/src/app.ts")
        #expect(RecentFileRows.start([rows()[0]], shown: "/w/src/app.ts", query: "")?.path == "/w/src/app.ts")
        #expect(RecentFileRows.start([], shown: nil, query: "") == nil)
    }
}

/// The cases of `stores/recentFiles.test.ts`.
@Suite("Recent files")
struct RecentFileListTests {
    /// "!" marks an edited one.
    private func list(_ names: String...) -> RecentFileList {
        RecentFileList(
            names.map { name in
                let isEdited = name.hasSuffix("!")
                return RecentFile(filePath: "/w/\(isEdited ? String(name.dropLast()) : name)", isEdited: isEdited)
            })
    }

    private func names(_ list: RecentFileList) -> [String] {
        list.files.map { FilePath.split($0.filePath).name + ($0.isEdited ? "!" : "") }
    }

    private func changed(_ start: RecentFileList, _ change: (inout RecentFileList) -> Void) -> [String] {
        var next = start
        change(&next)
        return names(next)
    }

    @Test("a file that shows goes to the top and keeps its mark")
    func touch() {
        let files = list("a", "b!", "c")
        #expect(changed(files) { $0.touch("/w/b") } == ["b!", "a", "c"])
        #expect(changed(files) { $0.touch("/w/d", most: 3) } == ["d", "a", "b!"])
        #expect(changed(files) { $0.touch("/w/a") } == names(files))
        for other in ["terminal:1", "untitled:k3j2x9"] {
            #expect(changed(files) { $0.touch(other) } == names(files))
        }
    }

    @Test("an edited file stays at its place, a new one goes to the top")
    func edit() {
        let files = list("a", "b!", "c")
        #expect(changed(files) { $0.markEdited("/w/c") } == ["a", "b!", "c!"])
        #expect(changed(files) { $0.markEdited("/w/d") } == ["d!", "a", "b!", "c"])
        #expect(changed(files) { $0.markEdited("/w/b") } == names(files))
        #expect(changed(files) { $0.remove("/w/b") } == ["a", "c"])
        #expect(changed(files) { $0.remove("/w/x") } == names(files))
    }

    @Test("two spellings of one name are two files")
    func spellings() {
        var files = list("\u{E9}")
        files.touch("/w/e\u{301}")
        #expect(files.files.count == 2)
        files.remove("/w/\u{E9}")
        #expect(files.paths.map { Array($0.unicodeScalars).count } == [5])
        #expect(list("\u{E9}") != list("e\u{301}"))
    }

    @Test("a saved list is capped, and is the same when it is read again")
    func saved() {
        let many = (0..<60).map { JSONValue.object(["filePath": .string("/w/\($0).ts")]) }
        #expect(RecentFileList(reading: .array(many))?.files.count == RecentFileList.mostFiles)
        #expect(RecentFileList(reading: .array([])) == nil)
        #expect(RecentFileList(reading: nil) == nil)
        let files = list("a", "b!")
        #expect(RecentFileList(reading: files.json) == files)
    }

    @Test("the workspace saved last is the last, and only so many stay")
    func workspaces() {
        var lists = RecentFileLists()
        for index in 0..<RecentFileLists.mostWorkspaces + 3 {
            lists.save(list("a"), for: "w\(index)")
        }
        #expect(lists.order.count == RecentFileLists.mostWorkspaces)
        #expect(lists["w2"] == nil && lists["w3"] != nil)
        lists.save(list("b"), for: "w3")
        #expect(lists.order.last == "w3")
        lists.save(RecentFileList(), for: "w3")
        #expect(lists["w3"] == nil)
        // A file has the order of the names, so it is put back after another window's change.
        var again = RecentFileLists(reading: lists.json)
        again.keepOrder(of: lists)
        #expect(again == lists)
    }
}
