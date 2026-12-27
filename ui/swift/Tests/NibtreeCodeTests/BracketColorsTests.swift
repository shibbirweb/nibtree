import Foundation
import NibtreeCode
import Testing

/// `src/lib/editor/bracketColors.test.ts`, and each bracket of the samples against the current app.
@Suite("Bracket colors")
struct BracketColorsTests {
    private func colored(_ text: String, _ language: NCodeLanguage = .js, lines: Range<Int>? = nil) -> [String] {
        let (source, units) = (NCodeSource(text, of: language), Array(text.utf16))
        var depths = NCodeDepths()
        return depths.brackets(in: lines ?? 0..<source.starts.count, of: source, language).map { bracket in
            let sign = String(decoding: [units[bracket.place]], as: UTF16.self)
            return sign + (bracket.color.map { String($0 + 1) } ?? "-unmatched")
        }
    }

    @Test("by depth, without those in strings and comments")
    func code() {
        #expect(colored("f(a[1], { b: '(' }) // )") == ["(1", "[2", "]2", "{2", "}2", ")1"])
    }

    @Test("lines in the middle know how deep they are")
    func middle() {
        let text = "function f() {\n  if (x) {\n    g([1]);\n  }\n}\n"
        #expect(colored(text, lines: 2..<3) == ["(3", "[1", "]1", ")3"])
    }

    @Test("what is put into a text has colors, but not the signs around it")
    func holes() {
        #expect(colored("(`a ${f({ x: [1] })} (b)`)") == ["(1", "(2", "{3", "[1", "]1", "}3", ")2", ")1"])
        #expect(colored("`${`${(a)}`}` + (b)") == ["(1", ")1", "(1", ")1"])
    }

    @Test("a page has colors in its scripts, styles and handlers only")
    func pages() {
        let page = "<p a=\"(x)\" onclick=\"go(1)\">(a) {b}</p>\n<script>\nf(<b, c);\n</script>\n"
            + "<style>\na { }\n</style>\n(c)"
        #expect(colored(page, .html) == ["(1", ")1", "(1", ")1", "{1", "}1"])
        #expect(colored("[a](b)\n```ts\nf()\n```", .md).isEmpty)
    }

    @Test("every bracket of a sample has the web's color", arguments: Sample.all)
    func samples(sample: Sample) throws {
        let source = NCodeSource(try sample.source(), of: sample.language)
        let lines = try sample.source().components(separatedBy: "\n")
        guard let web = try sample.webInks().brackets else {
            Issue.record("\(sample.ending) has no brackets: run `bun run ui:swift:inks`")
            return
        }
        var depths = NCodeDepths()
        var news: [String] = []
        for number in lines.indices {
            var own = Array(repeating: Character(" "), count: lines[number].utf16.count)
            for bracket in depths.brackets(in: number..<number + 1, of: source, sample.language) {
                own[bracket.place - source.starts[number]] = bracket.color.map { Character(String($0 + 1)) } ?? "x"
            }
            let ours = String(own).replacing(#/ +$/#, with: "")
            if ours != web[number], !sample.knownBrackets.contains(number + 1) {
                news.append(
                    "\(sample.ending):\(number + 1)\n  code \(lines[number])\n  web  \(web[number])\n  here \(ours)")
            }
        }
        #expect(news.isEmpty, "\(news.count) lines:\n\(news.joined(separator: "\n"))")
    }
}
