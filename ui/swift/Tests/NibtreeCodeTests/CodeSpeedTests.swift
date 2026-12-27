import Foundation
import NibtreeCode
import Testing

/// The time a long text takes grows with its length, not with the square of it.
@Suite("Code speed", .serialized)
struct CodeSpeedTests {
    #if DEBUG
        private static let lineCounts = (500, 2000)
    #else
        private static let lineCounts = (5000, 20_000)
    #endif

    @Test("a long file takes a time that grows with its length", arguments: Sample.all)
    func files(sample: Sample) throws {
        let sound = try sample.soundSource()
        let lineCount = sound.components(separatedBy: "\n").count - 1
        check(sample.ending, sample.language) { lines in
            String(repeating: sound, count: lines / lineCount + 1)
        }
    }

    /// Tags, quotes and comments in a tag, and brackets.
    @Test(
        "what never ends takes no longer",
        arguments: ["<a>", "<a b=\"", "<a b='c", "<a /* ", "<a>{", "<a b={(", "<a>{(]"])
    func unended(piece: String) {
        check(piece, .tsx) { lines in
            "x = " + String(repeating: piece + "\n", count: lines)
        }
    }

    @Test("closers that nothing waits for take no longer")
    func strayClosers() {
        check("stray closers", .tsx) { lines in
            String(repeating: "(\n", count: lines / 2) + String(repeating: "]\n", count: lines / 2)
        }
    }

    @Test("Cmd+D takes the next of many words, and a closing bracket finds the first of many lines")
    func commands() {
        let (few, many) = Self.lineCounts
        func text(_ lines: Int) -> String {
            "{\n" + String(repeating: "  (a) [b]\n", count: lines - 2) + "  cat\n  cat\n  "
        }
        let (short, long) = (text(few), text(many))
        let carets = { (text: String) in NCodeCarets(NCodeCaret(text.utf16.count)) }
        let clock = ContinuousClock()
        let next = Growth(few, many) { lines in
            let text = lines == few ? short : long
            // The last word is taken, so it goes round and looks at all before it.
            let end = text.utf16.count - 3
            let taken = NCodeCarets(NCodeCaret(end - 3..<end))
            let edits = NCodeEdits(text, carets: taken, language: .ts)
            return clock.measure { #expect(edits.nextOccurrence() != nil) } / .seconds(1)
        }
        print("Cmd+D: \(few) lines in \(next.short) s, \(many) in \(next.long) s")
        #expect(next.isSteady, "Cmd+D: \(next)")
        let (one, other) = (NCodeSource(short, of: .ts), NCodeSource(long, of: .ts))
        let bracket = Growth(few, many) { lines in
            let (text, source) = lines == few ? (short, one) : (long, other)
            let rules = NCodeTypingRules(closesBrackets: true, indents: true)
            return clock.measure {
                let typed = source.typed("}", at: carets(text), in: .ts, indent: NCodeIndent(), rules: rules)
                #expect(typed != nil)
            } / .seconds(1)
        }
        print("closing bracket: \(few) lines in \(bracket.short) s, \(many) in \(bracket.long) s")
        #expect(bracket.isSteady, "closing bracket: \(bracket)")
    }

    @Test("Collapse All and the lines pinned at the end take a time that grows with the length")
    func folds() {
        let (few, many) = Self.lineCounts
        let block = "f(a) {\n  if (a) {\n    b;\n  } else {\n    c;\n  }\n}\n[\n]\n// d\n"
        func source(_ lines: Int) -> NCodeSource {
            NCodeSource("{\n" + String(repeating: block, count: lines / 10) + "}\n", of: .ts)
        }
        let (short, long, clock) = (source(few), source(many), ContinuousClock())
        let growth = Growth(few, many) { lines in
            let source = lines == few ? short : long
            return clock.measure {
                var folding = NCodeFolding()
                let last = source.starts.count - 3
                let pinned = folding.sticky(top: last, below: { _ in last }, of: source, .ts, tabSize: 2)
                #expect(pinned == [0])
                #expect(NCodeFolding.all(in: source, .ts, tabSize: 2).count == 1)
            } / .seconds(1)
        }
        print("folds: \(few) lines in \(growth.short) s, \(many) in \(growth.long) s")
        #expect(growth.isSteady, "folds: \(growth)")
    }

    @Test("a search and Replace All take a time that grows with the length", arguments: ["word", "(\\w+)=", "aaaa"])
    func finding(_ search: String) throws {
        let (few, many) = Self.lineCounts
        let line = "  let word=\"wörd\"; aaaaaaaaaaaaaaaaaaaaaaaaaaaa // word\n"
        let texts = [few, many].map { NCodeFindText(String(repeating: line, count: $0)) }
        let query = NCodeFindQuery(search, replacement: "x", isPattern: search.contains("("))
        let find = try #require(try NCodeFind(query, words: NCodeWords(.ts)))
        let clock = ContinuousClock()
        let growth = Growth(few, many) { lines in
            let text = lines == few ? texts[0] : texts[1]
            return clock.measure {
                let changes = try? find.replacingAll(in: text, limit: NCodeFindLimit(.seconds(60)))
                #expect((changes?.count ?? 0) >= lines)
            } / .seconds(1)
        }
        print("find \(search): \(few) lines in \(growth.short) s, \(many) in \(growth.long) s")
        #expect(growth.isSteady, "find \(search): \(growth)")
    }

    // Made-up times: a real pause takes several times as long as it should on a busy machine.

    @Test("the measuring finds a work that takes the square")
    func square() {
        var runs = 0
        let growth = Growth(100, 400) { size in
            runs += 1
            return Double(size * size) / 1_000_000
        }
        #expect(!growth.isSteady, "\(growth)")
        #expect(runs == 2 * (Growth.rounds + Growth.moreRounds))
    }

    @Test("the measuring forgives a machine that was busy for a while")
    func busy() {
        var longRuns = 0
        // The first long ones take four times as long as they should.
        let growth = Growth(100, 400) { size in
            longRuns += size == 400 ? 1 : 0
            let isBusy = size == 400 && longRuns <= Growth.rounds
            return Double(size) / 10_000 * (isBusy ? 4 : 1)
        }
        #expect(growth.isSteady, "\(growth)")
        #expect(longRuns == Growth.rounds + Growth.moreRounds)
    }

    @Test(
        "commands at many carets take as long as the text, not its square",
        arguments: ["type", "comment", "sort", "move"])
    func commands(_ name: String) {
        let clock = ContinuousClock()
        let works: [String: @Sendable (NCodeEdits) -> NCodeEdit?] = [
            "type": { $0.carets.typed("x") }, "comment": { $0.commented() }, "sort": { $0.sorted() },
            "move": { $0.copied(down: true) },
        ]
        guard let work = works[name] else {
            Issue.record("no such command")
            return
        }
        func edits(_ lines: Int) -> NCodeEdits {
            let text = (0..<lines).map { "let value\(($0 * 7919) % lines) = \($0)" }.joined(separator: "\n")
            // One in every second line; sorting looks at all lines when nothing is selected.
            let starts = NCodeStarts.all(in: Array(text.utf16)).enumerated().filter { $0.offset % 2 == 0 }
            return NCodeEdits(text, carets: NCodeCarets(starts.map { NCodeCaret($0.element) }), language: .ts)
        }
        let (few, many) = Self.lineCounts
        let (short, long) = (edits(few), edits(many))
        let growth = Growth(few, many) { lines in
            clock.measure {
                if let edit = work(lines == few ? short : long) {
                    _ = edit.carets.moved(by: edit.changes)
                }
            } / .seconds(1)
        }
        print("\(name) at many carets: \(growth.short) s, then \(growth.long) s")
        #expect(growth.isSteady, "\(name): \(growth)")
    }

    private func check(_ name: String, _ language: NCodeLanguage, _ text: (Int) -> String) {
        let (few, many) = Self.lineCounts
        let (short, long) = (text(few), text(many))
        let clock = ContinuousClock()
        let growth = Growth(few, many) { lines in
            clock.measure { _ = NCodeHighlight.inks(lines == few ? short : long, of: language) } / .seconds(1)
        }
        print("\(name): \(few) lines in \(growth.short) s, \(many) in \(growth.long) s")
        #expect(growth.isSteady, "\(name): \(growth)")
    }
}

/// The best times of a work for one size and for four times that size.
struct Growth {
    /// Each is timed so often, and more often when that looks too slow.
    static let rounds = 3
    static let moreRounds = 12

    private(set) var short = Double.infinity
    private(set) var long = Double.infinity

    /// A square would take sixteen times as long.
    var isSteady: Bool { long < max(short, 0.005) * 10 }

    /// Both sizes in turns, so that a machine that is busy for a while slows both.
    /// `seconds` does the work for a size and says how long it took.
    init(_ few: Int, _ many: Int, _ seconds: (Int) -> Double) {
        for round in 0..<(Self.rounds + Self.moreRounds) {
            if round == Self.rounds, isSteady {
                return
            }
            short = min(short, seconds(few))
            long = min(long, seconds(many))
        }
    }
}
