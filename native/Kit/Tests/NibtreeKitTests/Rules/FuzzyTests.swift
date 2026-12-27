import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `fuzzy.test.ts`, and what the current app gives for more (`search-cases.json`).
@Suite("Fuzzy match")
struct FuzzyTests {
    private func places(_ query: String, _ target: String) -> [Int]? {
        FuzzyMatch(query, in: target)?.indices
    }

    private func score(_ query: String, _ target: String) -> Double {
        FuzzyMatch(query, in: target)?.score ?? -.infinity
    }

    @Test("gives the score and the places of the current app")
    func cases() throws {
        let lines = try MenuCases.lines("search-cases.json", "fuzzy")
        #expect(lines.count > 50)
        for line in lines {
            let parts = line.components(separatedBy: " | ")
            guard parts.count == 3 else {
                Issue.record("\(line)")
                continue
            }
            let match = FuzzyMatch(parts[0], in: parts[2])
            guard parts[1] != "-" else {
                #expect(match == nil, "\(line)")
                continue
            }
            let words = parts[1].split(separator: " ", omittingEmptySubsequences: false)
            let wanted = words[1].split(separator: ",").compactMap { Int($0) }
            #expect(match?.score == Double(String(words[0])), "\(line)")
            #expect(match?.indices == wanted, "\(line)")
        }
    }

    @Test("matches letters in order, ignoring case, and each word on its own")
    func letters() {
        #expect(places("gp", "Git: Push") == [0, 5])
        #expect(places("PUSH", "Git: Push") == [5, 6, 7, 8])
        #expect(places("hp", "Git: Push") == nil)
        #expect(places("pushx", "Git: Push") == nil)
        #expect(FuzzyMatch("   ", in: "Anything")?.score == 0)
        #expect(places("", "Anything") == [])
        #expect(places("push git", "Git: Push") == [0, 1, 2, 5, 6, 7, 8])
        #expect(places("git nope", "Git: Push") == nil)
    }

    @Test("prefers word starts, runs of letters and prefixes")
    func bonuses() {
        #expect(score("sc", "Git: Stash Changes") > score("sc", "Git: Discard"))
        #expect(score("push", "Git: Push") > score("push", "Git: Patch: Unshelve the shelf"))
        #expect(score("tog", "View: Toggle Case") > score("tog", "View: Photography"))
        #expect(places("fb", "fooBar") == [0, 3])
        #expect(score("fetch", "Git: Fetch") > score("fetch", "Git: LFS > Fetch LFS Objects"))
        #expect(score("save", "File: Save") > score("save", "File: Save Workspace As"))
        #expect(places("ab", "xa Ab") == [3, 4])
    }

    @Test("cuts long targets and words, and stays fast on them")
    func long() {
        let run = String(repeating: "a", count: 255)
        #expect(places("z", run + "z") == [255])
        #expect(places("z", run + "az") == nil)
        let word = String(repeating: "b", count: 70)
        #expect(places(word, String(repeating: "b", count: 66)) == Array(0..<64))
        #expect(places(word, String(repeating: "b", count: 63)) == nil)
        let time = ContinuousClock().measure {
            #expect(places("aaaa", String(repeating: "a", count: 10_000)) != nil)
        }
        #expect(time < .seconds(1))
    }

    @Test("counts code points, also where a sign has several")
    func points() {
        #expect(places("ü", "Gr\u{FC}\u{DF}e") == [2])
        // An accent apart, a sign outside of the first plane, and a flag of two.
        #expect(places("u", "Gru\u{308}n") == [2])
        #expect(places("k", "\u{1F600} k") == [2])
        #expect(places("k", "\u{1F1E7}\u{1F1E9} k") == [3])
    }
}

@Suite("Marked texts")
struct MarkedTextTests {
    @Test("the core counts code points, a screen UTF-16 units")
    func ranges() {
        #expect(MarkedText("cart.ts", [4, 5, 6, 7], offset: 4).ranges == [0..<4])
        #expect(MarkedText("abc").ranges.isEmpty)
        #expect(MarkedText("", [0]).ranges.isEmpty)
        #expect(MarkedText("\u{1F600}ab", [1]).ranges == [2..<3])
        #expect(MarkedText("a-b-c", [0, 2, 3]).ranges == [0..<1, 2..<4])
        // "e" and its accent: a match may end between them.
        #expect(MarkedText("cafe\u{301}.txt", [3]).ranges == [3..<4])
        #expect(MarkedText("\u{1F1E7}\u{1F1E9}x", [1, 2]).ranges == [2..<5])
        #expect(MarkedText("src", [0, 1]).behind("\u{1F600}/").ranges == [3..<5])
        #expect(MarkedText("src", [0, 1]).behind("\u{1F600}/").text == "\u{1F600}/src")
    }
}
