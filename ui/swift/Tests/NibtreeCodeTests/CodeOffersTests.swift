import Foundation
import NibtreeCode
import Testing

/// The words of the completion list, their order and what taking one does.
@Suite("Code completion")
struct CodeOffersTests {
    /// A text and what the web offers in it, written by `bun run ui:swift:words`.
    struct Case: Decodable, Sendable, CustomTestStringConvertible {
        let language: String
        let text: [String]
        let asked: Bool?
        let count: Int
        let rows: [String]

        var testDescription: String { "\(language) \((text.last ?? "").debugDescription), \(count) words" }

        static let all: [Case] = {
            let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Offers")
            do {
                let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                return try files.filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }.flatMap {
                    try JSONDecoder().decode([Case].self, from: Data(contentsOf: $0))
                }
            } catch {
                Issue.record(error)
                return []
            }
        }()
    }

    /// `|` is the caret.
    private func offered(
        _ marked: String, _ language: NCodeLanguage, isAsked: Bool = false
    ) -> (rows: [NCodeOfferRow], source: NCodeSource, caret: Int) {
        let caret = marked.utf16.firstIndex(of: 124).map { marked.utf16.distance(from: marked.startIndex, to: $0) } ?? 0
        let text = marked.replacingOccurrences(of: "|", with: "")
        let (source, units) = (NCodeSource(text, of: language), Array(text.utf16))
        let question = NCodeOfferQuestion(source, caret: caret, language: language, isAsked: isAsked)
        return (NCodeOffers.rows(question.groups(), to: caret) { Array(units[$0]) }, source, caret)
    }

    private func labels(_ marked: String, _ language: NCodeLanguage, isAsked: Bool = false) -> [String] {
        offered(marked, language, isAsked: isAsked).rows.map(\.offer.label)
    }

    @Test("the texts are there")
    func cases() {
        #expect(Case.all.count >= 40)
    }

    @Test("the list is the web's, with its order, kinds and marks", arguments: Case.all)
    func web(given: Case) throws {
        let language = try #require(NCodeLanguage(rawValue: given.language))
        let rows = offered(given.text.joined(separator: "\n"), language, isAsked: given.asked ?? false).rows
        let own = rows.prefix(given.rows.count).map { row in
            let marks = row.matches.flatMap { [String($0.lowerBound), String($0.upperBound)] }
            let offer = row.offer
            return [offer.label, offer.kind?.rawValue ?? "", offer.apply ?? "", marks.joined(separator: " ")]
                .joined(separator: "\t")
        }
        #expect(own == given.rows)
        #expect(rows.count == given.count)
    }

    // MARK: Words near the caret (`wordCompletion.test.ts`)

    private func near(_ marked: String, _ language: NCodeLanguage = .plain, typed: Int? = nil) -> [String] {
        let caret = marked.utf16.firstIndex(of: 124).map { marked.utf16.distance(from: marked.startIndex, to: $0) } ?? 0
        let source = NCodeSource(marked.replacingOccurrences(of: "|", with: ""), of: .plain)
        return NCodeNearWords.words(near: caret, in: source, language, without: typed.map { caret - $0 })
    }

    @Test("distinct words, the nearest to the caret first")
    func nearest() {
        let words = near("far away\nnear here\ncursor line|\nbelow near")
        #expect(words == ["cursor", "line", "below", "near", "here", "far", "away"])
    }

    @Test("not the word being typed")
    func typing() {
        #expect(near("value valueOf\nval|", typed: 3) == ["value", "valueOf"])
    }

    @Test("only the lines around the caret are read")
    func window() {
        let count = NCodeNearWords.lines
        var lines = Array(repeating: "same", count: count * 3)
        lines[0] = "faraway"
        lines[count * 2] = "nearby"
        #expect(near(lines.joined(separator: "\n") + "|") == ["same", "nearby"])
    }

    @Test("the list has an end")
    func bounded() {
        let words = near("|" + (0..<2000).map { "alpha\($0) beta\($0)" }.joined(separator: "\n"))
        #expect(words.count == NCodeNearWords.most)
        #expect(words.prefix(3) == ["alpha0", "beta0", "alpha1"])
    }

    @Test("signs that a language has in its words")
    func signs() {
        #expect(near("$scope my-var|", .ts) == ["$scope", "my", "var"])
        #expect(near("$scope my-var|", .css) == ["scope", "my-var"])
    }

    // MARK: Taking one

    /// Takes the row with a label and gives the text with its carets.
    private func taken(
        _ label: String, in marked: String, _ language: NCodeLanguage = .ts, main: Int = 0, isAsked: Bool = false
    ) -> String? {
        var (units, places): ([UInt16], [Int]) = ([], [])
        for unit in marked.utf16 {
            if unit == 124 {
                places.append(units.count)
            } else {
                units.append(unit)
            }
        }
        let source = NCodeSource(String(decoding: units, as: UTF16.self), of: language)
        let question = NCodeOfferQuestion(source, caret: places[main], language: language, isAsked: isAsked)
        let rows = NCodeOffers.rows(question.groups(), to: places[main]) { Array(units[$0]) }
        let carets = NCodeCarets(places.map { NCodeCaret($0) }, main: main)
        guard let row = rows.first(where: { $0.offer.label == label }),
            let edit = source.accepted(row, at: carets, in: language, indent: NCodeIndent(), indents: true)
        else {
            return nil
        }
        var next = edit.changes.applied(to: units)
        for caret in edit.carets.all.reversed() {
            next.insert(124, at: caret.head)
        }
        return String(decoding: next, as: UTF16.self)
    }

    @Test("a word goes in at every caret with the same letters before it, and leaves the others")
    func everywhere() {
        #expect(taken("total", in: "total\nto|\nx to|\nxy|", main: 0) == "total\ntotal|\nx total|\nxy|")
        #expect(taken("total", in: "total\nto|\nx to|\nxy|", main: 1) == "total\ntotal|\nx total|\nxy|")
        // The second one has the letters of the first.
        #expect(taken("aab", in: "aab\naa|a|", main: 0) == "aab\naab|a|")
    }

    @Test("the space after a property and the end of a tag come with them")
    func more() {
        #expect(taken("display", in: "a { dis| }", .css) == "a { display: | }")
        #expect(taken("/div", in: "<div>\n<|", .html) == "<div>\n</div>|")
        #expect(taken("div", in: "<div>\n</d|", .html) == "<div>\n</div>|")
        #expect(taken("text", in: "<input type=\"te|\">", .html) == "<input type=\"text|\">")
    }

    @Test("a line takes its indentation with the word")
    func indented() {
        #expect(taken("end", in: "def a\n  b\n  en|", .ruby) == "def a\n  b\nend|")
        #expect(taken("else", in: "def a\n  if b\n    c\n    el|", .ruby) == "def a\n  if b\n    c\n  else|")
    }

    @Test("a name that is being made gets no keywords, prose gets words only when asked")
    func quiet() {
        #expect(!labels("const re|", .ts).contains("return"))
        #expect(!labels("a.re|", .ts).contains("return"))
        #expect(labels("re|", .ts).contains("return"))
        #expect(labels("words wo|", .md).isEmpty)
        #expect(labels("words wo|", .md, isAsked: true) == ["words"])
    }

    @Test("a list holds while its word goes on, and no longer")
    func holds() throws {
        let units = Array("to to.".utf16)
        let source = NCodeSource("to to.", of: .rust)
        let group = try #require(
            NCodeOfferQuestion(source, caret: 4, language: .rust, isAsked: false).groups().first)
        #expect(group.start == 3 && group.least == 4)
        #expect(group.holds(to: 5) { Array(units[$0]) })
        #expect(!group.holds(to: 6) { Array(units[$0]) })
    }

    @Test("a long file takes no longer than a short one")
    func speed() {
        #if DEBUG
            let (few, many) = (5000, 20_000)
        #else
            let (few, many) = (20_000, 80_000)
        #endif
        func source(_ lines: Int) -> NCodeSource {
            NCodeSource(
                (0..<lines).map { "let value\($0) = \($0)" }.joined(separator: "\n") + "\nva", of: .plain)
        }
        let (short, long, clock) = (source(few), source(many), ContinuousClock())
        let growth = Growth(few, many) { lines in
            let source = lines == few ? short : long
            return clock.measure {
                let question = NCodeOfferQuestion(source, caret: source.length, language: .ts, isAsked: false)
                #expect(question.groups().count == 2)
            } / .seconds(1)
        }
        print("words: \(few) lines in \(growth.short) s, \(many) in \(growth.long) s")
        #expect(growth.isSteady, "words: \(growth)")
    }
}
