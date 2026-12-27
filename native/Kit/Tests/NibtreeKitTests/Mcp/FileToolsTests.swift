import Testing

@testable import NibtreeKit

/// The cases of `src/lib/mcp/fileTools.test.ts`, through the bridge and the stores: "/w" and "/v" are open.
@MainActor
@Suite("File tools of the MCP server", .timeLimit(.minutes(2)))
struct FileToolsTests {
    private func player(_ folders: [String] = ["/w", "/v"]) async throws -> ToolsPlayer {
        let player = try await ToolsPlayer(folders)
        player.player.fileCalls = []
        return player
    }

    private func edited(_ names: String..., in player: ToolsPlayer) async throws {
        for name in names {
            try await player.window.open(name).type("new")
        }
    }

    @Test("a new file is made in its workspace folder and opens; with open false it does not")
    func createsFiles() async throws {
        let player = try await player()
        defer { player.stop() }
        player.player.disk["/w/src/lib/money.ts"] = DiskText(text: "")
        let made = try await player.call("create_file", ["filePath": .string("/w/src/lib/money.ts")])
        #expect(made.structured == .object(["filePath": .string("/w/src/lib/money.ts"), "opened": .bool(true)]))
        #expect(player.player.fileCalls == ["create /w src/lib/money.ts"])
        #expect(player.tabs.shownFile == "/w/src/lib/money.ts")
        let closed = try await player.call("create_file", ["filePath": .string("/v/a.md"), "open": .bool(false)])
        #expect(closed.structured?["opened"] == .bool(false))
        #expect(player.tabs.shownFile == "/w/src/lib/money.ts")
        let folder = try await player.call("create_folder", ["folderPath": .string("/w/x/y")])
        #expect(folder.structured == .object(["folderPath": .string("/w/x/y")]))
    }

    @Test("nothing is made outside the folders, for the folders themselves, or without one")
    func refusesPlaces() async throws {
        let player = try await player()
        defer { player.stop() }
        #expect(
            try await player.refusal("create_file", ["filePath": .string("/nowhere/x")])
                == "Not inside an open workspace folder: /nowhere/x")
        #expect(
            try await player.refusal("create_folder", ["folderPath": .string("/w")])
                == "/w is a workspace folder and exists already")
        #expect(
            try await player.refusal("create_file", ["filePath": .string("relative.ts")])
                == "\"filePath\" must be an absolute path")
        #expect(player.player.fileCalls.isEmpty)
        let empty = try await ToolsPlayer([])
        defer { empty.stop() }
        #expect(
            try await empty.refusal("create_file", ["filePath": .string("/w/x")]) == "No folder is open in Nibtree")
    }

    @Test("a rename takes the tab and the clipboard along")
    func renames() async throws {
        let player = try await player()
        defer { player.stop() }
        try await player.window.open("a.ts")
        player.files.clipboard.take(.cut, ["/w/a.ts"])
        let done = try await player.call(
            "rename_path", ["entryPath": .string("/w/a.ts"), "newName": .string("basket.ts")])
        #expect(done.structured == .object(["from": .string("/w/a.ts"), "to": .string("/w/basket.ts")]))
        #expect(player.tabs.shownFile == "/w/basket.ts")
        #expect(player.files.clipboard.paths == ["/w/basket.ts"])
        let same = try await player.call(
            "rename_path", ["entryPath": .string("/w/b.ts"), "newName": .string("b.ts")])
        #expect(same.ok && player.player.fileCalls == ["rename /w/a.ts basket.ts"])
    }

    @Test("unsaved text, workspace folders and names of more than 255 bytes are refused")
    func refusesRenames() async throws {
        let player = try await player()
        defer { player.stop() }
        try await edited("a.ts", in: player)
        let refusals: [(String, String, String)] = [
            ("/w/a.ts", "x", "Save or revert a.ts first; it has unsaved changes (save_file saves it)"),
            ("/w", "x", "w is a workspace folder and cannot be renamed"),
            ("/nowhere/a", "b", "Not inside an open workspace folder: /nowhere/a"),
            ("/w/b.ts", "", "\"newName\" is required"),
            // 128 characters, 256 bytes.
            ("/w/b.ts", String(repeating: "é", count: 128), "\"newName\" is too long: a name holds at most 255 bytes"),
        ]
        for (path, name, wanted) in refusals {
            let arguments: [String: JSONValue] = ["entryPath": .string(path), "newName": .string(name)]
            #expect(try await player.refusal("rename_path", arguments) == wanted)
        }
        #expect(player.player.fileCalls.isEmpty)
        #expect(try await player.window.text(of: "/w/a.ts").text == "one\ntwo\nnew")
    }

    @Test("copies take the outermost entries, also of files with unsaved text")
    func copies() async throws {
        let player = try await player()
        defer { player.stop() }
        try await edited("a.ts", in: player)
        let paths = JSONValue.texts(["/w/a.ts", "/w/src", "/w/src/x.ts", "/v/v.ts"])
        let done = try await player.call("copy_paths", ["paths": paths, "targetFolder": .string("/w/lib")])
        #expect(done.ok, "\(done.text)")
        #expect(player.player.fileCalls == ["copy /w/a.ts /w/src /v/v.ts > /w/lib"])
        let itself: [String: JSONValue] = ["paths": .texts(["/w/src"]), "targetFolder": .string("/w/src/lib")]
        #expect(try await player.refusal("copy_paths", itself) == "A folder cannot be copied into itself")
        let outside: [String: JSONValue] = ["paths": .texts(["/w/a.ts"]), "targetFolder": .string("/nowhere")]
        #expect(
            try await player.refusal("copy_paths", outside) == "Not inside an open workspace folder: /nowhere")
        #expect(player.player.fileCalls.count == 1)
    }

    @Test("moves take the tabs along, and refuse unsaved text, folders of the workspace and a folder into itself")
    func moves() async throws {
        let player = try await player()
        defer { player.stop() }
        try await player.window.open("a.ts")
        try await edited("b.ts", in: player)
        let move = { (paths: [String], target: String) -> [String: JSONValue] in
            ["paths": .texts(paths), "targetFolder": .string(target)]
        }
        #expect(
            try await player.refusal("move_paths", move(["/w/a.ts", "/w/b.ts"], "/w/lib"))
                == "Save or revert b.ts first; it has unsaved changes (save_file saves it)")
        #expect(
            try await player.refusal("move_paths", move(["/v"], "/w"))
                == "v is a workspace folder and cannot be moved")
        #expect(
            try await player.refusal("move_paths", move(["/w/src"], "/w/src/x")) == "A folder cannot move into itself")
        let nothing = try await player.call("move_paths", move(["/w/a.ts"], "/w"))
        #expect(nothing.structured?["note"] == .string("Everything is in that folder already"))
        #expect(player.player.fileCalls.isEmpty)
        let done = try await player.call("move_paths", move(["/w/a.ts"], "/w/lib"))
        let moved: JSONValue = .object(["from": .string("/w/a.ts"), "to": .string("/w/lib/a.ts")])
        #expect(done.structured?["moved"] == .array([moved]))
        #expect(player.tabs.all.map(\.path) == ["/w/lib/a.ts", "/w/b.ts"])
    }

    @Test("the Trash closes the tabs of what went, and never one with unsaved text")
    func trashes() async throws {
        let player = try await player()
        defer { player.stop() }
        try await player.window.open("a.ts")
        try await edited("b.ts", in: player)
        for (paths, wanted) in [
            (["/w/a.ts", "/w/b.ts"], "Save or revert b.ts first; it has unsaved changes (save_file saves it)"),
            (["/w"], "w is a workspace folder and cannot be moved to the Trash"),
            (["/nowhere/.ssh"], "Not inside an open workspace folder: /nowhere/.ssh"),
        ] {
            #expect(try await player.refusal("trash_paths", ["paths": .texts(paths)]) == wanted)
        }
        #expect(player.player.fileCalls.isEmpty)
        // Someone types into a.ts while it goes: its tab stays with the text.
        player.player.holdsAlso.insert("file_trash")
        let call = try player.send("trash_paths", ["paths": .texts(["/w/a.ts", "/w/c.ts"])])
        #expect(await eventually { player.player.held.contains { $0.command == "file_trash" } })
        try await player.window.text(of: "/w/a.ts").type("late")
        let held = try #require(player.player.held.first { $0.command == "file_trash" })
        player.player.answer(held)
        #expect(try await player.answer(to: call).ok)
        #expect(player.tabs.all.map(\.path) == ["/w/a.ts", "/w/b.ts"])
        #expect(try await player.window.text(of: "/w/a.ts").text == "one\ntwo\nlate")
    }

    @Test("an error of the core is the answer")
    func failures() async throws {
        let player = try await player()
        defer { player.stop() }
        player.player.fileFailure = "a.ts already exists"
        #expect(
            try await player.refusal("rename_path", ["entryPath": .string("/w/b.ts"), "newName": .string("a.ts")])
                == "a.ts already exists")
        #expect(player.player.notes.isEmpty)
    }
}
