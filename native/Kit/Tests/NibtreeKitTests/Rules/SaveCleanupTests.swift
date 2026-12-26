import Testing

@testable import NibtreeKit

/// The cases of `saveCleanup.test.ts`. That it is one step to undo is the text view's, tested in the library.
@Suite("Clean-ups on save")
struct SaveCleanupTests {
    private func clean(_ text: String, _ change: (inout SaveCleanup) -> Void) -> String {
        var cleanup = SaveCleanup()
        change(&cleanup)
        return TextChange.applied(cleanup.changes(in: text), to: text)
    }

    @Test("changes nothing while everything is off")
    func off() {
        #expect(SaveCleanup().changes(in: "a  \n\n").isEmpty)
    }

    @Test("trims spaces and tabs at the end of lines")
    func trailing() {
        #expect(clean("a  \nb\t\n  \nc") { $0.trimsTrailingWhitespace = true } == "a\nb\n\nc")
        #expect(clean("clean\n") { $0.trimsTrailingWhitespace = true } == "clean\n")
        #expect(clean("é日本🌳 \t\nb ") { $0.trimsTrailingWhitespace = true } == "é日本🌳\nb")
    }

    @Test("keeps the line breaks of Markdown")
    func markdown() {
        let text = "line one  \nline two   \ntabbed \t\nsingle \n   \nend"
        let kept = clean(text) { cleanup in
            cleanup.trimsTrailingWhitespace = true
            cleanup.isMarkdown = true
        }
        #expect(kept == "line one  \nline two   \ntabbed\nsingle\n\nend")
        #expect(
            clean(text) { $0.trimsTrailingWhitespace = true } == "line one\nline two\ntabbed\nsingle\n\nend")
    }

    @Test("ends with a newline, only when there is none")
    func finalNewline() {
        #expect(clean("a") { $0.insertsFinalNewline = true } == "a\n")
        #expect(clean("a\n") { $0.insertsFinalNewline = true } == "a\n")
        #expect(clean("") { $0.insertsFinalNewline = true }.isEmpty)
        #expect(clean("a\n  ") { $0.insertsFinalNewline = true } == "a\n  \n")
        let both = { (text: String) in
            clean(text) { cleanup in
                cleanup.trimsTrailingWhitespace = true
                cleanup.insertsFinalNewline = true
            }
        }
        #expect(both("a\n  ") == "a\n")
        #expect(both("a  ") == "a\n")
        #expect(both("   ").isEmpty)
    }

    @Test("trims empty lines at the end down to one newline")
    func finalNewlines() {
        #expect(clean("a\n\n\n") { $0.trimsFinalNewlines = true } == "a\n")
        #expect(clean("a\n \n\t\n") { $0.trimsFinalNewlines = true } == "a\n")
        #expect(clean("a") { $0.trimsFinalNewlines = true } == "a")
        #expect(clean("a\n") { $0.trimsFinalNewlines = true } == "a\n")
        #expect(clean("\n\n") { $0.trimsFinalNewlines = true }.isEmpty)
    }

    @Test("does all three together")
    func all() {
        let all = { (text: String) in
            clean(text) { cleanup in
                cleanup.trimsTrailingWhitespace = true
                cleanup.insertsFinalNewline = true
                cleanup.trimsFinalNewlines = true
            }
        }
        #expect(all("a  \nb \n\n\n") == "a\nb\n")
        #expect(all("a  ") == "a\n")
    }

    @Test("leaves lines with a caret alone")
    func keptLines() {
        let kept = clean("typing \nother  \n\n\n") { cleanup in
            cleanup.trimsTrailingWhitespace = true
            cleanup.trimsFinalNewlines = true
            cleanup.keptLines = [1, 4]
        }
        #expect(kept == "typing \nother\n\n\n")
        let short = clean("a\n\n\n\n\n") { cleanup in
            cleanup.trimsFinalNewlines = true
            cleanup.keptLines = [3]
        }
        #expect(short == "a\n\n\n")
    }

    @Test("the caret stays on its text")
    func caret() {
        var cleanup = SaveCleanup()
        cleanup.trimsTrailingWhitespace = true
        cleanup.insertsFinalNewline = true
        // After the "t" of "two", then at the end, before the newline that is added.
        #expect(TextChange.moved(7, by: cleanup.changes(in: "one  \ntwo\t\nthree")) == 5)
        #expect(TextChange.moved(3, by: cleanup.changes(in: "abc")) == 3)
    }
}
