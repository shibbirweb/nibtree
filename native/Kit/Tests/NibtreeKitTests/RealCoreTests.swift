import Foundation
import Testing

@testable import NibtreeKit

/// The client over the real Rust core. One after the other, because they share its settings files.
@Suite("Real core", .serialized, .timeLimit(.minutes(5)))
struct RealCoreTests {
    @Test("answers many calls at once, and an unknown command with an error")
    func calls() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let roots = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<40 {
                group.addTask { try await client.openWorkspace(folderPath: folder).root }
            }
            var roots: [String] = []
            for try await root in group {
                roots.append(root)
            }
            return roots
        }
        #expect(roots == Array(repeating: folder, count: 40))
        let unknown = CoreError(kind: .invalid, message: "Unknown command: no_such_command")
        await #expect(throws: unknown) { try await client.call("no_such_command") }
    }

    @Test("starts only once in a process")
    func startsOnce() throws {
        _ = try RealCore.client()
        #expect(throws: CoreError.notStarted) { try CoreClient().start() }
    }

    @Test("a folder without a repository, a missing one and a file")
    func folders() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let workspace = try await client.openWorkspace(folderPath: folder)
        #expect(workspace.repos.isEmpty)
        #expect(folder.hasSuffix(workspace.name))
        #expect(try await client.discoverRepositories(workspaceRoot: folder).isEmpty)

        let missing = CoreError(kind: .invalid, message: "Folder does not exist: \(folder)/gone")
        await #expect(throws: missing) { try await client.openWorkspace(folderPath: "\(folder)/gone") }
        try RealCore.write("", to: "\(folder)/file")
        let notFolder = CoreError(kind: .invalid, message: "Not a folder: \(folder)/file")
        await #expect(throws: notFolder) { try await client.openWorkspace(folderPath: "\(folder)/file") }
        let error = await #expect(throws: CoreError.self) { try await client.getStatus(repoPath: folder) }
        #expect(error?.kind == .git)
    }

    @Test("settings go into the test's home, and the other windows hear of a change")
    func config() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        #expect(try await client.loadConfig(configName: .settings) == nil)
        let first = client.events(for: "first")
        let second = client.events(for: "second")
        let value = JSONValue.object(["é": .array([.number(1), .null, .string("日本")])])
        let patch = ConfigPatch(set: [ConfigPatchSet(path: ["editor", "test"], value: value)], remove: [["gone"]])
        try await client.updateConfig(configName: .settings, patch: patch, window: "first")
        let saved = try await client.loadConfig(configName: .settings)
        #expect(saved?["editor"]?["test"] == value)
        let file = RealCore.home.appendingPathComponent("\(AppInfo.settingsFolderName)/settings.json").path
        #expect(FileManager.default.fileExists(atPath: file))

        client.releaseWindow("first")
        client.releaseWindow("second")
        #expect(await collect(first).filter { $0.name == ConfigChangedEvent.name }.isEmpty)
        let heard = await collect(second).filter { $0.name == ConfigChangedEvent.name }
        #expect(heard.count == 1)
        var check = ReplyCheck(ConfigChangedEvent.name)
        for event in heard {
            let change = try check.add(event.json, as: ConfigChangedEvent.self)
            #expect(change == ConfigChangedEvent(configName: .settings, patch: patch))
        }
        #expect(check.problems == [])
    }

    @Test("a watched folder reports a change to its window only")
    func watching() async throws {
        let client = try RealCore.client()
        let repoPath = try await RealCore.newRepository(client)
        let events = client.events(for: "watching")
        let other = client.events(for: "not watching")
        try await client.watchWorkspace(workspaceRoot: repoPath, repoRoots: [repoPath], window: "watching")
        // New files until both events came: a watcher may miss what happens right after its start.
        let writing = Task {
            for number in 0..<200 {
                try RealCore.write("\(number)", to: "\(repoPath)/neu é \(number).txt")
                try await Task.sleep(for: .milliseconds(250))
            }
            client.releaseWindow("watching")
        }
        var repoCheck = ReplyCheck(RepoChangedEvent.name)
        var workspaceCheck = ReplyCheck(WorkspaceChangedEvent.name)
        var repoChange: RepoChangedEvent?
        var workspaceChange: WorkspaceChangedEvent?
        for await event in events {
            if event.name == RepoChangedEvent.name {
                repoChange = try repoCheck.add(event.json, as: RepoChangedEvent.self)
            } else if event.name == WorkspaceChangedEvent.name {
                workspaceChange = try workspaceCheck.add(event.json, as: WorkspaceChangedEvent.self)
            }
            if repoChange != nil && workspaceChange != nil {
                break
            }
        }
        writing.cancel()
        client.releaseWindow("watching")
        client.releaseWindow("not watching")
        #expect(repoChange?.repoPath == repoPath)
        #expect(repoChange?.workTree == true)
        #expect(workspaceChange?.workspaceRoot == repoPath)
        #expect(repoCheck.problems + workspaceCheck.problems == [])
        #expect(await collect(other).filter { $0.name == RepoChangedEvent.name }.isEmpty)
    }

    @Test("an editor's text goes as raw bytes and comes back")
    func rawText() async throws {
        let client = try RealCore.client()
        let content = "naïve 文件 🌱\r\n\"quoted\" \\ and\ta tab\n" + String(repeating: "日本語 line\n", count: 5000)
        let arguments: CoreArguments = ["tabPath": "untitled:test1", "workspaceId": "test"]
        try await client.callRaw("unsaved_write", arguments, text: content)
        let saved: JSONValue = try await client.call("unsaved_read", ["tabPath": "untitled:test1"])
        #expect(saved["text"] == .string(content))
        try await client.call("unsaved_remove", ["tabPaths": ["untitled:test1"]])
    }

    @Test("a search streams what it finds, then ends")
    func searching() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        try RealCore.write("a needle here\n", to: "\(folder)/naïve 文件 🌱.txt")
        let options: JSONValue = .object([
            "matchCase": .bool(false), "wholeWords": .bool(false), "regex": .bool(false),
        ])
        let search: CoreStream<JSONValue> = client.stream(
            "text_search",
            ["workspaceRoots": [folder], "searchId": 1, "query": "needle", "options": options], channel: "results")
        let messages = await collect(search.messages)
        #expect(try await search.reply.value == .null)
        let texts = messages.map { message in
            switch message {
            case .json(let data), .raw(let data): String(decoding: data, as: UTF8.self)
            }
        }
        #expect(texts.contains { $0.contains("naïve 文件 🌱.txt") })
    }

    @Test("a file that changes while the status reads it")
    func changingFile() async throws {
        let client = try RealCore.client()
        let repoPath = try await RealCore.newRepository(client)
        let filePath = "\(repoPath)/busy é.txt"
        try RealCore.write("start", to: filePath)
        // In the index, so that the status compares the contents.
        try await client.call("stage_files", ["repoPath": repoPath, "filePaths": ["busy é.txt"]])
        let writing = Task {
            var number = 0
            while !Task.isCancelled {
                number += 1
                try RealCore.write(String(repeating: "line \(number)\n", count: number % 3000), to: filePath)
                await Task.yield()
            }
        }
        for _ in 0..<50 {
            let snapshot = try await client.getStatus(repoPath: repoPath)
            #expect(snapshot.status?.files.map(\.path).contains("busy é.txt") == true)
        }
        writing.cancel()
        try await writing.value
    }
}
