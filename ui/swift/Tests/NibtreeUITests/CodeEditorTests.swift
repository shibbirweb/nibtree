import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// The edits, the wrapped rows and the selection's shape of CodeEditor.svelte's CodeMirror, and the editor's sizes.
@Suite("CodeEditor")
@MainActor
struct CodeEditorTests {
    /// `source` with its selection between two `|`, or a caret at one.
    private func edits(_ source: String, _ language: NCodeLanguage = .ts) -> (text: String, edits: NCodeEdits) {
        let parts = source.components(separatedBy: "|")
        let start = parts[0].utf16.count
        let stop = parts.count > 2 ? start + parts[1].utf16.count : start
        let text = parts.joined()
        return (text, NCodeEdits(text, selection: start..<stop, language: language))
    }

    /// What `make` leaves, with its selection marked the same way.
    private func after(
        _ source: String, _ language: NCodeLanguage = .ts, _ make: (NCodeEdits) -> NCodeEdit?
    ) -> String? {
        let (text, edits) = edits(source, language)
        guard let edit = make(edits) else {
            return nil
        }
        var units = Array(edit.applied(to: text).utf16)
        let mark = UInt16(ascii: "|")
        if !edit.selection.isEmpty {
            units.insert(mark, at: edit.selection.upperBound)
        }
        units.insert(mark, at: edit.selection.lowerBound)
        return String(decoding: units, as: UTF16.self)
    }

    @Test("Tab indents the lines of the selection, and Shift+Tab takes that back")
    func indentation() {
        #expect(after("a|b") { $0.indented() } == "  a|b")
        #expect(after("|a\nb|\nc") { $0.indented() } == "  |a\n  b|\nc")
        #expect(after("|a\n|b") { $0.indented() } == "  |a\n|b")
        #expect(after("    a|") { $0.outdented() } == "  a|")
        #expect(after("\ta|") { $0.outdented() } == "  a|")
        #expect(after(" |a") { $0.outdented() } == "|a")
        #expect(after("a|") { $0.outdented() } == nil)
    }

    @Test("tabs or four spaces, when the app says so")
    func otherIndent() {
        func after(_ source: String, _ indent: NCodeIndent, _ make: (NCodeEdits) -> NCodeEdit?) -> String? {
            let text = source.replacing("|", with: "")
            let caret = source.prefix { $0 != "|" }.utf16.count
            return make(NCodeEdits(text, selection: caret..<caret, language: .ts, indent: indent))?.applied(to: text)
        }
        let tabs = NCodeIndent(size: 4, tabSize: 4, usesTabs: true)
        #expect(after("a|b", tabs) { $0.indented() } == "\tab")
        #expect(after("\t\ta|", tabs) { $0.outdented() } == "\ta")
        #expect(after("\tif {|", tabs) { $0.newline() } == "\tif {\n\t\t")
        let four = NCodeIndent(size: 4, tabSize: 4)
        #expect(after("a|", four) { $0.indented() } == "    a")
        #expect(after("    f({|})", four) { $0.newline() } == "    f({\n        \n    })")
    }

    @Test("Return keeps the indentation, goes deeper after a bracket and opens a pair")
    func returns() {
        #expect(after("  a|b") { $0.newline() } == "  a\n  |b")
        #expect(after("  a|  b") { $0.newline() } == "  a\n  |b")
        #expect(after("if (a) {|") { $0.newline() } == "if (a) {\n  |")
        #expect(after("  f({|})") { $0.newline() } == "  f({\n    |\n  })")
        #expect(after("a {|", .plain) { $0.newline() } == "a {\n|")
        #expect(after("if a:|", .python) { $0.newline() } == "if a:\n  |")
        #expect(after("  |") { $0.newline() } == "\n  |")
        #expect(after("  a|b\nc") { $0.newline(below: true) } == "  ab\n  |\nc")
        #expect(after("|") { $0.newline() } == "\n|")
    }

    @Test("lines move, are copied and are deleted")
    func lines() {
        #expect(after("a|\nb") { $0.moved(down: true) } == "b\na|")
        #expect(after("a\n|b") { $0.moved(down: false) } == "|b\na")
        #expect(after("a|") { $0.moved(down: true) } == nil)
        #expect(after("|a") { $0.moved(down: false) } == nil)
        #expect(after("a|\nb") { $0.copied(down: true) } == "a\na|\nb")
        #expect(after("a|\nb") { $0.copied(down: false) } == "a|\na\nb")
        #expect(after("abc|\nd\ne") { $0.deleted() } == "d|\ne")
        #expect(after("a\nb|") { $0.deleted() } == "a|")
        #expect(after("|") { $0.deleted() } == nil)
    }

    @Test("Cmd+/ comments and uncomments")
    func comments() {
        #expect(after("  a|") { $0.commented() } == "  // a|")
        #expect(after("  // a|") { $0.commented() } == "  a|")
        #expect(after("|a\n\n  b|") { $0.commented() } == "// |a\n\n//   b|")
        #expect(after("a|", .python) { $0.commented() } == "# a|")
        #expect(after("a|", .css) { $0.commented() } == "/* a| */")
        #expect(after("/* a| */", .css) { $0.commented() } == "a|")
        #expect(after("a|", .json) { $0.commented() } == nil)
    }

    private func rows(_ line: String, columns: CGFloat) -> [String] {
        let units = Array(line.utf16)
        let offsets = (0...units.count).map { CGFloat($0) * 10 }
        return NCodeWrap.rows(units, offsets: offsets, width: columns * 10).map {
            String(decoding: units[$0], as: UTF16.self)
        }
    }

    @Test("a long line wraps after its spaces, and inside a word only when nothing else fits")
    func wrapping() {
        #expect(rows("", columns: 5) == [""])
        #expect(rows("ab cd", columns: 5) == ["ab cd"])
        #expect(rows("ab cd ef", columns: 5) == ["ab ", "cd ef"])
        // A space takes room too: `cd` fits after `ab ` only with one more column.
        #expect(rows("ab cd e", columns: 4) == ["ab ", "cd e"])
        #expect(rows("abcdefgh", columns: 3) == ["abc", "def", "gh"])
        #expect(rows("well-known", columns: 6) == ["well-", "known"])
        #expect(rows("a -12", columns: 4) == ["a ", "-12"])
        #expect(rows("a\u{1F600}b", columns: 2) == ["a", "\u{1F600}", "b"])
    }

    @Test("only the outside of a selection has round corners")
    func corners() {
        let first = CGRect(x: 100, y: 0, width: 300, height: 20)
        let middle = CGRect(x: 0, y: 20, width: 400, height: 40)
        let last = CGRect(x: 0, y: 60, width: 150, height: 20)
        #expect(NSelectionShape.corners([first]) == [.all])
        #expect(
            NSelectionShape.corners([first, middle, last]) == [
                [.topLeft, .topRight], [.topLeft, .bottomRight], [.bottomLeft, .bottomRight],
            ])
        let short = CGRect(x: 0, y: 20, width: 100, height: 20)
        #expect(NSelectionShape.corners([first, short]) == [.all, .all])
    }

    private func look(_ value: String, lineNumbers: Bool = true, wrap: Bool = false) -> NCodeEditorLook {
        NCodeEditorLook(value: value, language: .plain, lineNumbers: lineNumbers, wrap: wrap)
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool { abs(value - expected) < 0.02 }

    @Test("the editor is its lines and CodeMirror's padding, and wraps in its width")
    func sizes() {
        let line = GMFontSize.code * 1.25
        #expect(near(look("").contentHeight(width: 300), line + 8))
        #expect(near(look("a\nb").contentHeight(width: 300), 2 * line + 8))
        #expect(look("a").gutter == GMCodeEditorTokens.gutterMinWidth)
        #expect(look("a", lineNumbers: false).gutter == 0)
        #expect(near(NCodeEditorLook.gutter(lines: 12_345), 5 * NCodePage.advance + 22))
        let long = String(repeating: "word ", count: 40)
        #expect(look(long).overflows(CGSize(width: 300, height: 400)))
        #expect(!look(long, wrap: true).overflows(CGSize(width: 300, height: 400)))
        #expect(look(long, wrap: true).contentHeight(width: 300) > 2 * line + 8)
    }

    @Test("Windows newlines become plain ones")
    func newlines() {
        #expect(NCodeLines.normalized("a\r\nb\rc\n") == "a\nb\nc\n")
        #expect(NCodeLines.normalized("a\r\r\nb") == "a\n\nb")
        #expect(NCodeLines.normalized("a\nb") == "a\nb")
    }
}

/// The macOS text view an editor becomes.
@Suite("CodeEditor text")
@MainActor
struct CodeEditorTextTests {
    @Test("typing, the editor's own edits and undo are heard, a text set from outside is not")
    func editing() {
        let text = NCodeEditorText()
        var heard: [String] = []
        text.onedit = { heard.append($0) }
        text.load("one\r\ntwo")
        #expect(text.string == "one\ntwo")
        #expect(text.lineCount == 2)
        #expect(heard.isEmpty)
        text.setSelectedRange(NSRange(location: 0, length: 0))
        text.insertTab(nil)
        #expect(heard == ["  one\ntwo"])
        text.replace(with: "three")
        #expect(text.string == "three")
        #expect(heard.count == 1)
    }

    @Test("a row is as high as the web's, also the empty last one")
    func rows() {
        let text = NCodeEditorText()
        text.load("one\ntwo\n")
        let height = NCodeEditorLook.line.height
        let lines = text.lines(from: 0, to: 200)
        #expect(lines.map(\.number) == [1, 2, 3])
        #expect(lines.map(\.isActive) == [true, false, false])
        for (index, line) in lines.enumerated() {
            #expect(abs(line.box.minY - (4 + CGFloat(index) * height)) < 0.02)
            #expect(abs(line.box.height - height) < 0.02)
        }
        #expect(abs(text.codeSize.height - (3 * height + 8)) < 0.02)
    }

    @Test("code is colored, and only shown when it is read only")
    func colors() {
        let text = NCodeEditorText()
        text.language = .json
        text.paint(.dark)
        text.load("{\"a\": 1}")
        let color = text.storage.attribute(.foregroundColor, at: 6, effectiveRange: nil) as? NSColor
        #expect(color?.cgColor == Palette.dark.cgColor(.tokNumber))
        text.isEditable = false
        text.insertTab(nil)
        #expect(text.string == "{\"a\": 1}")
    }
}
