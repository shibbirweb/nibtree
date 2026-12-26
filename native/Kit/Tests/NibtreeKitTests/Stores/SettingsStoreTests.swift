import Foundation
import Testing

@testable import NibtreeKit

/// The settings store over a core the test plays: what is written, when, and what stays when something fails.
@MainActor
@Suite("Settings store", .timeLimit(.minutes(1)))
struct SettingsStoreTests {
    /// A core that keeps the files' text as the test sets it, and what it is asked to write.
    @MainActor
    private final class Player {
        let core: FakeCore
        let store: SettingsStore
        /// JSON, or the message of an error.
        var files: [String: Result<String, CoreError>] = [:]
        var writes: [CoreCall] = []
        var failsToWrite = false
        private var playing: Task<Void, Never>?

        init(saveDelay: Duration = .milliseconds(20)) throws {
            let (client, core) = try FakeCore.client()
            self.core = core
            store = SettingsStore(client: client, windowLabel: "test", saveDelay: saveDelay)
            playing = Task { [weak self] in
                while let call = await core.nextCall() {
                    self?.play(call)
                }
            }
        }

        deinit {
            playing?.cancel()
        }

        private func play(_ call: CoreCall) {
            switch call.command {
            case "config_dir": core.answer(call, #""/home/.nibtree-native""#)
            case "load_config":
                switch files[argument("configName", of: call)?.text ?? ""] {
                case .success(let json): core.answer(call, json)
                case .failure(let error): core.fail(call, #"{"kind":"invalid","message":"\#(error.message)"}"#)
                case nil: core.answer(call, "null")
                }
            case "update_config" where failsToWrite, "save_config" where failsToWrite:
                core.fail(call, #"{"kind":"io","message":"The disk is full"}"#)
            default:
                writes.append(call)
                core.answer(call, "null")
            }
        }

        func argument(_ name: String, of call: CoreCall) -> JSONValue? {
            (try? CoreJSON.decode(JSONValue.self, from: call.arguments))?[name]
        }

        func patch(_ index: Int) throws -> ConfigPatch {
            let patch = try #require(argument("patch", of: writes[index]))
            return try CoreJSON.decode(ConfigPatch.self, from: CoreJSON.encode(patch))
        }

        /// Another window changed a file.
        func send(_ patch: ConfigPatch, file: ConfigName) throws {
            let event = ConfigChangedEvent(configName: file, patch: patch)
            let json = Data(try Samples.json(event).utf8)
            core.send(CoreEvent(name: ConfigChangedEvent.name, json: json), to: .window("test"))
        }
    }

    private static let unreadable = CoreError(kind: .invalid, message: "settings.json is not valid JSON")

    private func change(_ key: String, _ value: JSONValue) -> ConfigPatch {
        ConfigPatch(set: [ConfigPatchSet(path: [key], value: value)])
    }

    @Test("reads both files, and writes only what changed, once for changes close together")
    func saves() async throws {
        let player = try Player()
        player.files = [
            "settings": .success(#"{"theme":"dark","future":1}"#), "state": .success(#"{"sidebarWidth":300}"#),
        ]
        await player.store.load()
        #expect(player.store.folder == "/home/.nibtree-native")
        #expect(player.store.preferences[Preferences.theme] == .dark)
        #expect(player.store.state.leftWidth == 300)
        #expect(player.store.problem == nil)
        player.store.set(Preferences.uiFontSize, to: 14)
        player.store.set(Preferences.uiFontSize, to: 15)
        player.store.set(Preferences.wordWrap, to: false)
        #expect(await eventually { player.writes.count == 1 })
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.writes.count == 1)
        #expect(player.writes.first?.command == "update_config")
        #expect(player.writes.first?.windowLabel == "test")
        #expect(try player.patch(0) == change("uiFontSize", .number(15)))
        player.store.update { $0.leftWidth = 320 }
        await player.store.close()
        #expect(try player.patch(1) == change("sidebarWidth", .number(320)))
    }

    @Test("a dragged edge is saved once, when the drag is over")
    func dragged() async throws {
        let player = try Player()
        await player.store.load()
        // Reading ends with a save of its own.
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.writes.isEmpty)
        for width in stride(from: 261.0, through: 300, by: 1) {
            player.store.adjust { $0.leftWidth = width }
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.store.state.leftWidth == 300)
        #expect(player.writes.isEmpty)
        player.store.keepLayout()
        #expect(await eventually { player.writes.count == 1 })
        #expect(try player.patch(0) == change("sidebarWidth", .number(300)))
        await player.store.close()
    }

    @Test("never writes to a file that cannot be read, and says so")
    func broken() async throws {
        let player = try Player()
        player.files = ["settings": .failure(Self.unreadable)]
        await player.store.load()
        #expect(player.store.preferences == Preferences())
        #expect(player.store.loadErrors == [.settings: Self.unreadable.message])
        #expect(
            player.store.problem
                == SettingsProblem(
                    title: "settings.json could not be read",
                    detail: "It is left as it is. Open Settings to try again or reset it."))
        player.store.set(Preferences.theme, to: .dark)
        player.store.update { $0.isRightOpen = false }
        await player.store.flush()
        // The other file still is.
        #expect(player.writes.count == 1)
        #expect(player.writes.first.flatMap { player.argument("configName", of: $0) } == .string("state"))
        // Nor is another window's change taken, which that window could not have written either.
        try player.send(change("theme", .string("light")), file: .settings)
        try await Task.sleep(for: .milliseconds(50))
        #expect(player.store.preferences[Preferences.theme] == .dark)

        player.files = ["settings": .success(#"{"tabSize":8}"#)]
        await player.store.reload(.settings)
        #expect(player.store.loadErrors.isEmpty)
        #expect(player.store.problem == nil)
        #expect(player.store.preferences[Preferences.tabSize] == 8)
        #expect(player.store.preferences[Preferences.theme] == .system)
    }

    @Test("a slider's steps apply at once and are written once, when its drag ends")
    func slider() async throws {
        let player = try Player()
        await player.store.load()
        // Reading ends with a save of what changed meanwhile, which must be over.
        try await Task.sleep(for: .milliseconds(100))
        for size in [13.5, 14, 14.5] {
            player.store.adjust(Preferences.uiFontSize, to: size)
        }
        #expect(player.store.preferences[Preferences.uiFontSize] == 14.5)
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.writes.isEmpty)
        player.store.keepLayout()
        #expect(await eventually { player.writes.count == 1 })
        #expect(try player.patch(0) == change("uiFontSize", .number(14.5)))
    }

    @Test("another window that opens or removes something recent changes the list here")
    func recentOfOthers() async throws {
        let player = try Player()
        player.files = ["state": .success(#"{"recentFolders":["/a","/b"]}"#)]
        await player.store.load()
        try player.send(change("recentFolders", .texts(["/c é", "/a"])), file: .state)
        #expect(
            await eventually {
                RecentEntry.all(player.store.state, besides: nil).map(\.label) == ["c é", "a"]
            })
    }

    @Test("a reset replaces a file that cannot be read")
    func reset() async throws {
        let player = try Player()
        player.files = ["settings": .failure(Self.unreadable), "state": .failure(Self.unreadable)]
        await player.store.load()
        #expect(player.store.problem?.title == "settings.json and state.json could not be read")
        await player.store.resetPreferences()
        await player.store.resetState()
        #expect(player.store.loadErrors.isEmpty)
        #expect(player.writes.map(\.command) == ["save_config", "save_config"])
        let written = player.writes.first.flatMap { player.argument("value", of: $0) }
        #expect(written == .object(Preferences().json))
    }

    @Test("takes what another window changed, but keeps its own layout and what it has not written")
    func otherWindows() async throws {
        let player = try Player()
        await player.store.load()
        player.store.set(Preferences.uiFontSize, to: 15)
        try player.send(change("theme", .string("dark")), file: .settings)
        #expect(await eventually { player.store.preferences[Preferences.theme] == .dark })
        #expect(player.store.preferences[Preferences.uiFontSize] == 15)
        #expect(await eventually { player.writes.count == 1 })
        #expect(try player.patch(0) == change("uiFontSize", .number(15)))

        try player.send(change("sidebarWidth", .number(500)), file: .state)
        try player.send(change("recentFolders", .texts(["/theirs"])), file: .state)
        #expect(await eventually { player.store.state.recentFolders == ["/theirs"] })
        #expect(player.store.state.leftWidth == 260)
        await player.store.flush()
        #expect(player.writes.count == 1)
    }

    @Test("says once that it cannot save, and sends the change again with the next one")
    func failure() async throws {
        // Only the test itself saves.
        let player = try Player(saveDelay: .seconds(50))
        await player.store.load()
        player.failsToWrite = true
        player.store.set(Preferences.theme, to: .dark)
        await player.store.flush()
        #expect(player.store.problem == SettingsProblem(title: "Could not save settings", detail: "The disk is full"))
        player.store.dismissProblem()
        await player.store.flush()
        #expect(player.store.problem == nil)
        player.failsToWrite = false
        player.store.set(Preferences.tabSize, to: 2)
        await player.store.flush()
        #expect(try player.patch(0).set.map(\.path) == [["tabSize"], ["theme"]])
    }

    @Test("a change made before a slow core answers stays, and nothing is written before that")
    func early() async throws {
        let player = try Player()
        player.files = ["settings": .success(#"{"tabSize":8}"#)]
        player.store.set(Preferences.theme, to: .dark)
        await player.store.flush()
        #expect(player.writes.isEmpty)
        await player.store.load()
        #expect(player.store.preferences[Preferences.theme] == .dark)
        #expect(player.store.preferences[Preferences.tabSize] == 8)
        #expect(await eventually { player.writes.count == 1 })
        #expect(try player.patch(0) == change("theme", .string("dark")))
    }

    @Test("a wait ends with the work, or when the time is up")
    func timeLimit() async {
        await TimeLimit.wait(.seconds(50), for: Task {})
        let never = Task<Void, Never> { try? await Task.sleep(for: .seconds(50)) }
        await TimeLimit.wait(.milliseconds(20), for: never)
        never.cancel()
    }
}
