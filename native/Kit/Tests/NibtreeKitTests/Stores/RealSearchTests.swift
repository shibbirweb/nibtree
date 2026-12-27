import Foundation
import Testing

@testable import NibtreeKit

/// The search of files over the real core.
@MainActor
@Suite("Search on the real core", .serialized, .timeLimit(.minutes(5)))
struct RealSearchTests {
    private func open(_ folderPaths: [String]) async throws -> (search: FileSearch, store: WorkspaceStore) {
        let store = WorkspaceStore(
            client: try RealCore.client(), windowLabel: "search \(UUID().uuidString)", scanDelay: .milliseconds(200))
        await store.open(folderPaths: folderPaths)
        let search = FileSearch(workspace: store)
        search.open {}
        return (search, store)
    }

    private func close(_ search: FileSearch, _ store: WorkspaceStore) {
        search.close()
        store.close()
        store.client.releaseWindow(store.windowLabel)
    }

    private func find(_ query: String, _ search: FileSearch) async -> [SearchRow] {
        search.ask(query)
        _ = await eventually { search.answered == query && !search.isIndexing }
        return search.results.rows
    }

    @Test("the reply has no field that Swift lacks")
    func reply() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        try RealCore.write("1", to: "\(folder)/a.ts")
        var check = ReplyCheck("file_search_query")
        let arguments: CoreArguments = ["workspaceRoots": [folder], "query": "a.ts:3:4", "limit": 5]
        let found = try await check.run(client, arguments, as: FileSearchResults.self)
        #expect(check.problems == [])
        #expect(found.line == 3 && found.column == 4)
    }

    @Test("finds difficult names, and marks what matches")
    func names() async throws {
        let client = try RealCore.client()
        let folder = try await RealCore.newFolder(client)
        let long = String(repeating: "lang", count: 25) + ".txt"
        for name in ["cafe\u{301}.txt", "\u{645}\u{644}\u{641}.txt", "\u{1F1E7}\u{1F1E9} k\u{1F600}.md", long] {
            try RealCore.write("1", to: "\(folder)/\(name)")
        }
        let (search, store) = try await open([folder])
        defer { close(search, store) }
        for (query, count) in [("cafe", 1), ("\u{645}\u{644}\u{641}", 1), ("k\u{1F600}", 1), ("langlanglang", 1)] {
            let rows = await find(query, search)
            #expect(rows.count == count, "\(query)")
            for row in rows {
                let units = Array(row.name.text.utf16)
                let marked = row.name.ranges.flatMap { units[$0] }
                #expect(String(decoding: marked, as: UTF16.self) == query)
            }
        }
        // A file that comes while the popup is open is found.
        #expect(await find("spaeter", search).isEmpty)
        try RealCore.write("1", to: "\(folder)/spaeter.txt")
        #expect(await eventually { search.results.rows.count == 1 })
    }

    @Test("a letter's answer in 20,000 files comes fast")
    func speed() async throws {
        let folder = try await RealCore.newFolder(try RealCore.client())
        for part in 0..<40 {
            try FileManager.default.createDirectory(atPath: "\(folder)/d\(part)", withIntermediateDirectories: true)
            for number in 0..<500 {
                try RealCore.write("", to: "\(folder)/d\(part)/datei-\(part * 500 + number).txt")
            }
        }
        let (search, store) = try await open([folder])
        defer { close(search, store) }
        #expect(await find("datei", search).count == FileSearch.mostRows)
        #expect(search.results.matched == 20_000)
        var answers: [Duration] = []
        for query in ["d", "da", "dat", "date", "datei-1", "datei-19", "datei-199"] {
            let start = ContinuousClock.now
            search.ask(query)
            while search.answered != query, ContinuousClock.now < start + .seconds(10) {
                try await Task.sleep(for: .milliseconds(1))
            }
            answers.append(ContinuousClock.now - start)
            #expect(search.answered == query)
        }
        answers.sort()
        let median = answers[answers.count / 2]
        print("the slowest letter in 20,000 files: \(answers[answers.count - 1]), the median: \(median)")
        // A debug build beside the tests of other suites, which Swift Testing cannot hold back from here. One letter
        // may meet a busy moment of the machine, so the median counts: far from the 50 ms that the app has.
        #expect(median < .seconds(1))
    }

    @Test("typed fast, the last answer is never an empty one that was given up")
    func fast() async throws {
        let folder = try await RealCore.newFolder(try RealCore.client())
        for number in 0..<300 {
            try RealCore.write("", to: "\(folder)/datei-\(number).txt")
        }
        let (search, store) = try await open([folder])
        defer { close(search, store) }
        #expect(await find("datei", search).count == FileSearch.mostRows)
        for _ in 0..<100 {
            for query in ["d", "da", "dat"] {
                search.ask(query)
                await Task.yield()
            }
            #expect(await find("date", search).count == FileSearch.mostRows)
        }
    }

    @Test("the messy demo: a file of every repository, also of one in another", .enabled(if: RealCore.messyDemo != nil))
    func demo() async throws {
        let demo = try #require(RealCore.messyDemo)
        let (search, store) = try await open([demo])
        defer { close(search, store) }
        let repositories = store.repositories.map(\.root)
        #expect(repositories.count > 5)
        for repository in repositories {
            guard let file = Self.anyFile(of: repository, besides: repositories) else {
                continue
            }
            // Its whole path below the folder, so that no other file is better.
            let path = WorkspacePaths.relative(to: store.folders[0].root, file)
            let rows = await find(path, search)
            #expect(rows.contains { WorkspacePaths.isSame($0.path, file) }, "\(path)")
        }
    }

    /// The first file that git has of a repository and that lies in no other one.
    private static func anyFile(of repository: String, besides others: [String]) -> String? {
        let listed = (try? runGit(["-C", repository, "ls-files", "-z"])) ?? Data()
        return String(decoding: listed, as: UTF8.self).split(separator: "\0").lazy
            .map { WorkspacePaths.join(repository, String($0)) }
            .first { path in
                var isFolder: ObjCBool = false
                return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) && !isFolder.boolValue
            }
    }
}
