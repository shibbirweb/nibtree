import Foundation
import NibtreeCode
import Testing

/// What the find bar finds and puts in, beside what the current app's own code does (`code-find.ts`).
@Suite("Find")
struct CodeFindTests {
    private struct Fixture: Decodable {
        struct Case: Decodable {
            let search: String
            let flags: String
            let isPattern: Bool
            let replace: String
            /// False for a pattern that is a mistake.
            let isValid: Bool
            let results: [Result]

            var query: NCodeFindQuery {
                NCodeFindQuery(
                    search, replacement: replace, matchesCase: flags.contains("c"), wholeWords: flags.contains("w"),
                    isPattern: isPattern)
            }

            var name: String { "\(isPattern ? "/\(search)/" : "\"\(search)\"")\(flags)" }
        }

        struct Result: Decodable {
            let found: String
            let next: String
            let put: String
        }

        let texts: [String]
        let cases: [Case]
    }

    private static let limit = NCodeFindLimit(.seconds(60))

    private static let fixture: Fixture? = {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Samples/find.inks.json")
        return try? JSONDecoder().decode(Fixture.self, from: Data(contentsOf: file))
    }()

    /// A pattern that can match the end of a line, which CodeMirror searches in another way: there it leaves out some
    /// empty matches, and stops at the first one that does not count.
    private static func goesOverLines(_ pattern: String) -> Bool {
        ["\\s", "\\W", "\\D", "\\n", "\\r", "[^"].contains { pattern.contains($0) }
    }

    /// JavaScript puts in "undefined" for a group without a text.
    private static let undefined: Set<String> = [
        "(?:(a)|b)*c", "(?:(\\d)|(\\w))+", "(?:x|(a)(b))\\1?", "(a*)*b",
    ]

    private static func words(_ match: NCodeMatch?) -> String {
        match.map { "\($0.range.lowerBound)-\($0.range.upperBound)\($0.isPrecise ? "" : "~")" } ?? ""
    }

    private static func put(_ find: NCodeFind, _ text: String) throws -> String {
        let looked = NCodeFindText(text)
        let changes = NCodeChanges(try find.replacingAll(in: looked, limit: limit))
        return String(decoding: changes.applied(to: looked.units), as: UTF16.self)
    }

    private static func isEmpty(_ words: Substring) -> Bool {
        let ends = words.split(separator: "-")
        return ends.count == 2 && ends[0] == ends[1]
    }

    @Test("every search finds what the current app finds, and puts in the same")
    func cases() throws {
        let fixture = try #require(Self.fixture, "Samples/find.inks.json is missing: run bun run ui:swift:inks")
        #expect(fixture.cases.count > 200)
        var differences: [String] = []
        func compare(_ name: String, _ own: String, _ web: String) {
            if own != web {
                differences.append("\(name)\n  own \(own.debugDescription)\n  web \(web.debugDescription)")
            }
        }
        for given in fixture.cases {
            let find: NCodeFind?
            do {
                find = try NCodeFind(given.query, words: NCodeWords(.plain))
            } catch {
                compare("\(given.name) is refused: \(error)", "a mistake", given.isValid ? "right" : "a mistake")
                continue
            }
            guard let find, given.isValid else {
                compare(given.name, find == nil ? "nothing to look for" : "right", "a mistake")
                continue
            }
            let isOverLines = given.isPattern && Self.goesOverLines(given.search)
            for (index, text) in fixture.texts.enumerated() {
                let (looked, web) = (NCodeFindText(text), given.results[index])
                let name = "\(given.name) in text \(index)"
                let all = try find.all(in: looked, limit: Self.limit).matches
                if isOverLines {
                    // Without the empty ones both find the same.
                    compare(
                        name, all.filter { !$0.range.isEmpty }.map(Self.words).joined(separator: " "),
                        web.found.split(separator: " ").filter { !Self.isEmpty($0) }.joined(separator: " "))
                    if !web.found.split(separator: " ").contains(where: Self.isEmpty) {
                        compare("\(name), put in", try Self.put(find, text), web.put)
                    }
                    continue
                }
                compare(name, all.map(Self.words).joined(separator: " "), web.found)
                if !Self.undefined.contains(given.search) {
                    compare("\(name), put in", try Self.put(find, text), web.put)
                }
                let middle = text.utf16.count / 2
                let space = Array(text.utf16)[middle...].firstIndex(of: 32) ?? 0
                let next = try find.first(from: space, in: looked, limit: Self.limit)
                compare("\(name), next", Self.words(next), web.next)
            }
        }
        for difference in differences {
            Issue.record("\(difference)")
        }
    }

    private func find(_ pattern: String, _ text: String, replacement: String = "") throws -> [String] {
        let find = try NCodeFind(
            NCodeFindQuery(pattern, replacement: replacement, isPattern: true), words: NCodeWords(.plain))
        let looked = NCodeFindText(text)
        return try #require(find).all(in: looked, limit: Self.limit).matches.map {
            String(decoding: looked.units[$0.range], as: UTF16.self)
        }
    }

    @Test("a group without a text puts in nothing, also one that only an earlier round had")
    func groups() throws {
        func put(_ pattern: String, _ replacement: String, _ text: String) throws -> String {
            let query = NCodeFindQuery(pattern, replacement: replacement, isPattern: true)
            return try Self.put(try #require(try NCodeFind(query, words: NCodeWords(.plain))), text)
        }
        #expect(try put("(?:(a)|b)*c", "[$1]", "abc bac") == "[] [a]")
        #expect(try put("(?:(\\d)|(\\w))+", "[$1$2]", "1a a1") == "[a] [1]")
        #expect(try put("(x)?y", "$1.", "y xy") == ". x.")
        #expect(try put("(?:(?:(a)|b)*;)+", "[$1]", "a;b; b;a;") == "[] [a]")
        #expect(try put("a", "1\\r2\\r\\n3\\n", "a") == "1\n2\n3\n")
    }

    @Test("what cannot be said to macOS is refused with a reason")
    func refused() {
        for pattern in [
            "(?i:a)", "(?<a>x)|(?<a>y)", "(?<=(a|b)c)d", "(?<=(a)\\1)b", "(?:(a)|b)*\\1", "(?<=(a+)(b+))c",
        ] {
            #expect(throws: NCodeFindProblem.self, "\(pattern)") {
                try NCodeFind(NCodeFindQuery(pattern, isPattern: true), words: NCodeWords(.plain))
            }
        }
        let deep = String(repeating: "(", count: 5000) + String(repeating: ")", count: 5000)
        #expect(throws: NCodeFindProblem.self) {
            try NCodeFind(NCodeFindQuery(deep, isPattern: true), words: NCodeWords(.plain))
        }
    }

    @Test("a lookbehind reaches as far as the line is long, and over lines")
    func lookbehind() throws {
        let long = String(repeating: "a", count: 3000)
        #expect(try find("(?<=x\\w*)b", "x\(long)b \(long)b\nb") == ["b"])
        #expect(try find("(?<=x\\s*)b", "x\n\n\nb\ny b") == ["b"])
    }

    @Test("a pattern that never ends is given up", arguments: ["(a+)+$", "(a|aa)+$", "(a*)*b"])
    func endless(pattern: String) throws {
        let find = try #require(
            try NCodeFind(NCodeFindQuery(pattern, isPattern: true), words: NCodeWords(.plain)))
        let text = NCodeFindText(String(repeating: "a", count: 60) + "!")
        let clock = ContinuousClock()
        let time = clock.measure {
            #expect(throws: NCodeFindLimit.Passed.self) {
                try find.all(in: text, limit: NCodeFindLimit(.milliseconds(200)))
            }
        }
        #expect(time < .seconds(5))
    }

    @Test("a search ends when its task is cancelled")
    func cancelled() async throws {
        let find = try #require(
            try NCodeFind(NCodeFindQuery("(a+)+$", isPattern: true), words: NCodeWords(.plain)))
        let text = NCodeFindText(String(repeating: "a", count: 60) + "!")
        let task = Task.detached { try find.all(in: text, limit: NCodeFindLimit(.seconds(60))).matches.count }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
