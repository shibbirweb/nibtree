import Testing

@testable import NibtreeKit

/// The cases of `reloadChange.test.ts`, and how texts are compared and moved.
@Suite("Reload change")
struct ReloadChangeTests {
    private func applied(_ previous: String, _ next: String) -> String {
        TextChange.applied([ReloadChange.between(previous, next)].compactMap { $0 }, to: previous)
    }

    @Test("nothing for the same text")
    func same() {
        #expect(ReloadChange.between("a\nb\n", "a\nb\n") == nil)
    }

    @Test("only the lines a log got, or the middle that changed")
    func smallest() {
        #expect(
            ReloadChange.between("one\ntwo\n", "one\ntwo\nthree\n") == TextChange(from: 8, to: 8, insert: "three\n"))
        #expect(ReloadChange.between("a\nb\nc\n", "a\nX\nc\n") == TextChange(from: 2, to: 3, insert: "X"))
    }

    @Test(
        "a shorter or empty file, repeated text, and characters of two units",
        arguments: [
            ["one\ntwo\n", ""], ["", "fresh\n"], ["aaaa", "aa"], ["aa", "aaaa"], ["abcabc", "abc"],
            ["log\nlog\n", "log\n"],
            ["a🌳b", "a🌲b"], ["🌳", "🌳🌳"], ["é", "e\u{301}"], ["👩‍👩‍👧", "👩‍👧"],
        ])
    func others(texts: [String]) {
        #expect(Array(applied(texts[0], texts[1]).utf16) == Array(texts[1].utf16))
    }

    @Test("a place moves with its text")
    func places() {
        let changes = [TextChange(from: 2, to: 4, insert: ""), TextChange(from: 6, to: 6, insert: "xyz")]
        #expect([0, 2, 3, 4, 6, 7].map { TextChange.moved($0, by: changes) } == [0, 2, 2, 2, 4, 8])
    }

    @Test("every kind of line end is one, and two spellings of an accent are two texts")
    func lines() {
        #expect(EditorLines.normalized("a\r\nb\rc\n") == "a\nb\nc\n")
        #expect(EditorLines.normalized("a\r\r\nb") == "a\n\nb")
        #expect(EditorLines.normalized("\u{FEFF}a\n").unicodeScalars.first == "\u{FEFF}")
        #expect(EditorLines.isSame("é", "é"))
        #expect(!EditorLines.isSame("\u{E9}", "e\u{301}"))
        #expect(!EditorLines.isSame("a", "b"))
        // Written down: a kept text of an earlier start is compared by it.
        #expect(EditorLines.mark(of: "") == "0-cbf29ce484222325")
        #expect(EditorLines.mark(of: "a") == "1-af63dc4c8601ec8c")
    }
}
