import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

private let esc = "\u{1B}"

private func ran(_ text: String, columns: Int = 10, rows: Int = 4, scrollback: Int = 100) -> NTerminalCore {
    var core = NTerminalCore(columns: columns, rows: rows, scrollback: scrollback)
    core.feed(text.utf8)
    return core
}

/// What a program writes, and what becomes of it.
@Suite("TerminalView output")
struct TerminalOutputTests {
    @Test("text, line ends and the cursor")
    func text() {
        let core = ran("one\r\ntwo\rT\u{08}t")
        #expect(core.text == "one\ntwo")
        #expect(core.grid.x == 1)
        #expect(core.grid.y == 1)
    }

    @Test("a full line goes on below, and its text stays one line")
    func wraps() {
        let core = ran("0123456789ab")
        #expect(core.grid.lines[1].continues)
        #expect(core.text == "0123456789ab")
        #expect(ran("\(esc)[?7l0123456789ab").text == "012345678b")
    }

    @Test("a character or a command may be cut over two writes")
    func pieces() {
        var core = NTerminalCore(columns: 10, rows: 2, scrollback: 0)
        for byte in "\u{E9}\(esc)[31m\u{65E5}".utf8 {
            core.feed([byte])
        }
        #expect(core.text == "\u{E9}\u{65E5}")
        #expect(core.grid.lines[0].cells[1].style.ink == .indexed(1))
        #expect(core.grid.x == 3)
    }

    @Test("accents join their letter, and a wide character that is cut leaves blanks")
    func cells() {
        #expect(ran("e\u{301}x").text == "e\u{301}x")
        #expect(ran("e\u{301}x").grid.x == 2)
        #expect(ran("\u{65E5}\rx").text == "x")
        #expect(ran("012345678\u{65E5}").grid.lines[1].cells[0].width == 2)
    }

    @Test("lines that scroll away are kept, up to the limit")
    func scrolls() {
        let text = (1...6).map(String.init).joined(separator: "\r\n")
        let kept = ran(text)
        #expect(kept.grid.base == 2)
        #expect(kept.text == "1\n2\n3\n4\n5\n6")
        #expect(ran(text, scrollback: 0).text == "3\n4\n5\n6")
        #expect(ran(text, scrollback: 0).grid.dropped == 2)
    }

    @Test("only the rows between the margins scroll")
    func margins() {
        let core = ran("a\r\nb\r\nc\r\nd\(esc)[2;3r\(esc)[3;1H\n")
        #expect(core.text == "a\nc\n\nd")
        #expect(core.grid.base == 0)
    }

    @Test("erasing, inserting and deleting")
    func edits() {
        #expect(ran("abcdef\(esc)[3D\(esc)[K").text == "abc")
        #expect(ran("abcdef\(esc)[3D\(esc)[1K").text == "    ef")
        #expect(ran("abcdef\(esc)[4D\(esc)[2P").text == "abef")
        #expect(ran("abcdef\(esc)[4D\(esc)[2@").text == "ab  cdef")
        #expect(ran("a\r\nb\r\nc\(esc)[2;1H\(esc)[M").text == "a\nc")
        #expect(ran("a\r\nb\(esc)[1;1H\(esc)[L").text == "\na\nb")
        #expect(ran("a\r\nb\(esc)[2J").text == "")
    }

    @Test("a full-screen program gives the screen back")
    func alternate() {
        var core = ran("shell\(esc)[?1049h\(esc)[Hvim")
        #expect(core.isAlternate)
        #expect(core.text == "vim")
        core.feed("\(esc)[?1049l$".utf8)
        #expect(core.text == "shell$")
    }

    @Test("colors and marks")
    func styles() {
        let style = { (text: String) in ran(text + "x").grid.lines[0].cells[0].style }
        #expect(style("\(esc)[1;4;91m").marks == .bold)
        #expect(style("\(esc)[1;4;91m").underline == .single)
        #expect(style("\(esc)[1;4;91m").ink == .indexed(9))
        #expect(style("\(esc)[4:3m").underline == .curly)
        #expect(style("\(esc)[38;5;208;1m").ink == .indexed(208))
        #expect(style("\(esc)[38;5;208;1m").marks == .bold)
        #expect(style("\(esc)[48;2;1;2;3m").paper == .rgb(red: 1, green: 2, blue: 3))
        #expect(style("\(esc)[48:2::1:2:3m").paper == .rgb(red: 1, green: 2, blue: 3))
        #expect(style("\(esc)[31;1m\(esc)[m") == NTerminalStyle())
    }

    @Test("titles, bells, answers and line drawing")
    func rest() {
        let core = ran("\(esc)]0;home\u{07}\u{07}\(esc)[2;3H\(esc)[6n\(esc)]11;?\(esc)\\\(esc)(0qx")
        #expect(core.title == "home")
        #expect(core.bells == 1)
        #expect(core.replies == "\(esc)[2;3R")
        #expect(core.asked == [11])
        #expect(core.words(1) == "  \u{2500}\u{2502}")
    }
}

/// Size, selection, keys and the pointer.
@Suite("TerminalView logic")
struct TerminalLogicTests {
    @Test("lines wrap anew at another width, but not the cursor's")
    func reflow() {
        var core = ran("0123456789ab\r\n$ ")
        core.resize(columns: 6, rows: 4)
        #expect(core.text == "0123456789ab\n$ ")
        #expect(core.grid.lines[1].continues)
        #expect(core.words(0) == "012345")
        core.resize(columns: 20, rows: 4)
        #expect(core.words(0) == "0123456789ab")
        #expect(core.words(core.grid.base + core.grid.y) == "$ ")
        #expect(core.grid.lines.count == core.grid.base + core.grid.rows)
    }

    @Test("fewer rows scroll, more rows bring lines back")
    func rows() {
        var core = ran("1\r\n2\r\n3\r\n4")
        core.resize(columns: 10, rows: 2)
        #expect(core.grid.base == 2)
        #expect(core.grid.y == 1)
        core.resize(columns: 10, rows: 5)
        #expect(core.grid.base == 0)
        #expect(core.grid.y == 3)
        #expect(core.text == "1\n2\n3\n4")
    }

    @Test("clear keeps the cursor's line")
    func clears() {
        var core = ran("1\r\n2\r\n3\r\n4\r\n$ ")
        core.clear()
        #expect(core.text == "$ ")
        #expect(core.grid.y == 0)
        #expect(core.grid.lines.count == 4)
    }

    @Test("the grid leaves room for the scroll bar")
    func grid() {
        let grid = NTerminalPlan.grid(in: CGSize(width: 468, height: 154), advance: 7.8, cellHeight: 15)
        #expect(grid.columns == 59)
        #expect(grid.rows == 10)
        let least = NTerminalPlan.grid(in: CGSize(width: 1, height: 1), advance: 7.8, cellHeight: 15)
        #expect(least.columns == 2)
        #expect(least.rows == 1)
        #expect(NTerminalPlan.cellWidth(advance: 7.8, columns: 59) == CGFloat(460) / 59)
    }

    @Test("the slider stands for the rows in view")
    func slider() {
        #expect(NTerminalPlan.slider(first: 0, rows: 10, lines: 10, height: 100) == nil)
        #expect(NTerminalPlan.slider(first: 10, rows: 10, lines: 20, height: 100) == 50..<100)
        #expect(NTerminalPlan.first(sliderTop: 50, rows: 10, lines: 20, height: 100) == 10)
        #expect(NTerminalPlan.first(sliderTop: -5, rows: 10, lines: 20, height: 100) == 0)
    }

    @Test("words, whole lines and text over several lines")
    func selection() {
        let core = ran("cd (src) x\r\n0123456789ab")
        let word = core.word(at: NTerminalSpot(line: 0, column: 5))
        #expect(core.words(of: word) == "src")
        #expect(core.words(of: core.wholeLine(at: NTerminalSpot(line: 2, column: 0))) == "0123456789ab")
        let both = NTerminalSelection(
            anchor: NTerminalSpot(line: 1, column: 2), head: NTerminalSpot(line: 0, column: 9))
        #expect(core.words(of: both) == "x\n01")
        #expect(both.columns(of: 0, count: 10) == 9..<10)
        #expect(both.columns(of: 2, count: 10) == nil)
    }

    @Test("keys")
    func keys() {
        #expect(NTerminalKey.up.text([], applicationCursor: false) == "\(esc)[A")
        #expect(NTerminalKey.up.text([], applicationCursor: true) == "\(esc)OA")
        #expect(NTerminalKey.left.text(.option, applicationCursor: true) == "\(esc)[1;3D")
        #expect(NTerminalKey.function(1).text([], applicationCursor: false) == "\(esc)OP")
        #expect(NTerminalKey.function(12).text(.shift, applicationCursor: false) == "\(esc)[24;2~")
        #expect(NTerminalKey.tab.text(.shift, applicationCursor: false) == "\(esc)[Z")
        #expect(NTerminalKey.control("c") == "\u{03}")
        #expect(NTerminalKey.control("[") == esc)
        #expect(NTerminalKey.control("1") == nil)
        #expect(NTerminalKey(code: 0) == nil)
    }

    @Test("a program hears only the pointer it asked for")
    func pointer() {
        var modes = NTerminalCore.Modes()
        let down = NTerminalPress(kind: .down, button: 0, modifiers: [], column: 4, row: 2)
        let drag = NTerminalPress(kind: .drag, button: 0, modifiers: .control, column: 4, row: 2)
        #expect(down.text(modes) == nil)
        modes.mouse = .clicks
        #expect(down.text(modes) == "\(esc)[M %#")
        #expect(drag.text(modes) == nil)
        modes.mouse = .drags
        modes.mouseIsText = true
        #expect(drag.text(modes) == "\(esc)[<48;5;3M")
    }
}

/// The app's side of a terminal.
@Suite("TerminalView terminal")
@MainActor
struct TerminalTests {
    @Test("answers and typed text go to the app, pastes in their marks")
    func input() {
        let terminal = NTerminal()
        var sent: [String] = []
        terminal.oninput = { sent.append($0) }
        terminal.write("\(esc)[5n")
        terminal.input("a")
        terminal.paste("b\nc")
        terminal.write("\(esc)[?2004h")
        terminal.paste("d\(esc)[201~e")
        #expect(sent == ["\(esc)[0n", "a", "b\rc", "\(esc)[200~de\(esc)[201~"])
    }

    @Test("an editor that asks for the background gets the theme's")
    func colors() {
        let terminal = NTerminal()
        var sent = ""
        terminal.oninput = { sent += $0 }
        terminal.write("\(esc)]11;?\u{07}")
        #expect(sent == "\(esc)]11;rgb:ffff/ffff/ffff\(esc)\\")
    }

    @Test("earlier output stays in view while more comes, until something is typed")
    func scrolling() {
        let terminal = NTerminal()
        terminal.write(String(repeating: "line\r\n", count: 40))
        let end = terminal.first
        terminal.scroll(by: -5)
        terminal.write("more\r\n")
        #expect(terminal.first == end - 5)
        terminal.input("x")
        #expect(terminal.first == end + 1)
    }

    @Test("the size is told once, when it is new")
    func size() {
        let terminal = NTerminal()
        var sizes: [[Int]] = []
        terminal.onresize = { sizes.append([$0, $1]) }
        terminal.tellSize()
        terminal.fit(
            CGSize(width: 400, height: 100), metrics: NTerminalMetrics(fontSize: GMFontSize.code, ligatures: false))
        terminal.tellSize()
        terminal.tellSize()
        #expect(sizes == [[terminal.columns, terminal.rows]])
        #expect(terminal.columns < 80)
    }
}

extension Windowed {
    @Suite("TerminalView in a window")
    @MainActor
    struct TerminalViewWindowTests {
        @Test("the app gets a terminal of the view's size")
        func opens() async throws {
            var opened: NTerminal?
            let view = NTerminalView(label: "Terminal", onready: { opened = $0 })
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: view.frame(width: 300, height: 100))
            window.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(300))
            let terminal = try #require(opened)
            #expect(terminal.surface?.frame.size == CGSize(width: 288, height: 94))
            #expect(terminal.columns < 40)
            #expect(terminal.surface?.accessibilityLabel() == "Terminal")
        }
    }
}
