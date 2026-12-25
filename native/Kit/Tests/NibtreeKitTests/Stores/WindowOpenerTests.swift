import Foundation
import Testing

@testable import NibtreeKit

/// Which folder a window opens and what it tells the core, over a core the test plays.
@MainActor
@Suite("Window opener", .timeLimit(.minutes(1)))
struct WindowOpenerTests {
    /// Answers every call at once, but keeps those of the commands in `holds` for the test.
    @MainActor
    private final class Player {
        let core: FakeCore
        let store: WorkspaceStore
        let settings: SettingsStore
        let opener: WindowOpener
        var holds: Set<String> = []
        var held: [CoreCall] = []
        var calls: [CoreCall] = []
        /// The window that has each folder already.
        var owners: [String: String] = [:]
        var focused: [String] = []
        var titles: [String] = []
        private var playing: Task<Void, Never>?

        init() throws {
            let (client, core) = try FakeCore.client()
            self.core = core
            store = WorkspaceStore(client: client, windowLabel: "test")
            settings = SettingsStore(client: client, windowLabel: "test")
            opener = WindowOpener(client: client, windowLabel: "test", store: store, settings: settings)
            opener.focus = { [weak self] in self?.focused.append($0) }
            opener.showTitle = { [weak self] in self?.titles.append($0) }
            playing = Task { [weak self] in
                while let call = await core.nextCall() {
                    self?.play(call)
                }
            }
        }

        func stop() {
            opener.close()
            playing?.cancel()
        }

        private func play(_ call: CoreCall) {
            calls.append(call)
            if holds.contains(call.command) {
                held.append(call)
            } else {
                answer(call)
            }
        }

        func answer(_ call: CoreCall) {
            switch call.command {
            case "open_workspace":
                let folderPath = arguments(of: call)["folderPath"]?.text ?? ""
                if folderPath.hasSuffix("gone") {
                    core.fail(call, #"{"kind":"invalid","message":"Folder does not exist: \#(folderPath)"}"#)
                } else {
                    let name = FilePath.split(folderPath).name
                    core.answer(call, #"{"root":"\#(folderPath)","name":"\#(name)","repos":[]}"#)
                }
            case "native_window_owner":
                let folderPath = arguments(of: call)["folderPaths"]?.texts.first ?? ""
                core.answer(call, owners[folderPath].map { "\"\($0)\"" } ?? "null")
            case "native_window_open":
                core.fail(call, #"{"kind":"invalid","message":"no"}"#)
            default:
                core.answer(call, "null")
            }
        }

        func arguments(of call: CoreCall) -> JSONValue {
            (try? CoreJSON.decode(JSONValue.self, from: call.arguments)) ?? .null
        }

        /// The folder each call of a command was about.
        func folders(of command: String) -> [String] {
            calls.filter { $0.command == command }.map { call in
                let arguments = arguments(of: call)
                return arguments["folderPath"]?.text ?? arguments["folderPaths"]?.texts.joined(separator: " ") ?? ""
            }
        }
    }

    private let loaded = Task<Void, Never> {}

    @Test("a folder becomes the title, the last session and what the core knows of the window")
    func opens() async throws {
        let player = try Player()
        defer { player.stop() }
        #expect(await player.opener.open(folderPath: "/work/é"))
        await player.opener.finish()
        #expect(player.titles == ["é"])
        #expect(player.settings.state.lastSession == ["/work/é"])
        #expect(player.settings.state.isSessionRecorded)
        #expect(player.folders(of: "native_window_shown") == ["/work/é"])
        #expect(await player.opener.open(folderPath: "/gone") == false)
        #expect(player.opener.content == WindowContent(folderPaths: ["/work/é"]))
        player.opener.closeFolder()
        await player.opener.finish()
        #expect(player.titles == ["é", "Nibtree Native"])
        #expect(player.settings.state.sessionSteps.isEmpty)
        #expect(player.folders(of: "native_window_shown") == ["/work/é", ""])
    }

    @Test("a folder of another window brings that one to the front, except at the start")
    func owner() async throws {
        let player = try Player()
        defer { player.stop() }
        player.owners["/a"] = "window-2"
        #expect(await player.opener.open(folderPath: "/a") == false)
        #expect(player.focused == ["window-2"])
        #expect(player.folders(of: "open_workspace") == [])
        let own = WindowStart(label: "test", open: WindowContent(folderPaths: ["/a"]))
        await player.opener.begin(own, launchPath: "/b", loading: loaded)
        #expect(player.focused == ["window-2"])
        #expect(player.folders(of: "open_workspace") == ["/a"])
    }

    @Test("a saved folder that is gone is told, and does not come back at the next start")
    func gone() async throws {
        let player = try Player()
        defer { player.stop() }
        let start = WindowStart(label: "test", open: WindowContent(folderPaths: ["/x/gone"]))
        await player.opener.begin(start, launchPath: nil, loading: loaded)
        await player.opener.finish()
        #expect(player.store.problem?.title == "Could not open gone")
        #expect(player.folders(of: "native_window_shown") == [""])
        #expect(player.settings.state.lastSession.isEmpty)
    }

    @Test("without folders of its own it opens the command line's, else the last session, once that is read")
    func starts() async throws {
        let launched = try Player()
        defer { launched.stop() }
        await launched.opener.begin(.usual, launchPath: "/launch", loading: loaded)
        #expect(launched.folders(of: "open_workspace") == ["/launch"])

        let player = try Player()
        defer { player.stop() }
        let settings = player.settings
        let loading = Task {
            try? await Task.sleep(for: .milliseconds(100))
            settings.update { $0.lastSession = ["/last"] }
        }
        await player.opener.begin(.usual, launchPath: nil, loading: loading)
        #expect(player.folders(of: "open_workspace") == ["/last"])
    }

    @Test("only the last of several folders opens, and none in a window that closed")
    func late() async throws {
        let player = try Player()
        defer { player.stop() }
        player.holds = ["native_window_owner"]
        let opener = player.opener
        let first = Task { await opener.open(folderPath: "/first") }
        #expect(await eventually { player.held.count == 1 })
        let second = Task { await opener.open(folderPath: "/second") }
        #expect(await eventually { player.held.count == 2 })
        player.held.reversed().forEach { player.answer($0) }
        #expect(await first.value == false)
        #expect(await second.value)
        #expect(player.folders(of: "open_workspace") == ["/second"])

        player.held = []
        let third = Task { await opener.open(folderPath: "/third") }
        #expect(await eventually { player.held.count == 1 })
        opener.close()
        player.answer(player.held[0])
        #expect(await third.value == false)
        #expect(player.folders(of: "open_workspace") == ["/second"])
        #expect(player.folders(of: "native_window_shown") == ["/second"])
        // The session is what was open, not the empty window that is left.
        #expect(player.settings.state.lastSession == ["/second"])
    }

    @Test("what a window shows is told one after the other")
    func order() async throws {
        let player = try Player()
        defer { player.stop() }
        player.holds = ["native_window_shown"]
        #expect(await player.opener.open(folderPath: "/a"))
        #expect(await player.opener.open(folderPath: "/b"))
        #expect(await eventually { player.held.count == 1 })
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.folders(of: "native_window_shown") == ["/a"])
        player.answer(player.held.removeFirst())
        #expect(await eventually { player.held.count == 1 })
        #expect(player.folders(of: "native_window_shown") == ["/a", "/b"])
    }

    @Test("says when a new window cannot be opened")
    func refused() async throws {
        let player = try Player()
        defer { player.stop() }
        #expect(await player.opener.openWindow(.nothing) == nil)
        #expect(player.store.problem?.title == "Could not open a new window")
        #expect(player.store.problem?.detail == "no")
    }
}
