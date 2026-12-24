import CoreGraphics
import Testing

@testable import NibtreeUI

/// Typing, Return, Backspace and the toolbar's formats, told by the Markdown they make.
@Suite("MarkdownEditor typing")
struct MarkdownEditorDraftTests {
    private func draft(_ text: String, _ block: Int = 0, _ offset: Int = .max) -> NRichDraft {
        var draft = NRichDraft(NRichReader.read(text).document)
        draft.place(block, offset)
        return draft
    }

    private func written(_ draft: NRichDraft) -> String {
        NRichWriter.write(draft.document.tops)
    }

    /// Types one character after the other, as a person does.
    private func type(_ text: String, into draft: inout NRichDraft) {
        for character in text {
            if character == "\n" {
                if !draft.applyRulesBeforeReturn() {
                    draft.breakBlock()
                }
            } else {
                draft.type(String(character))
                _ = draft.applyRules(after: String(character))
            }
        }
    }

    @Test(
        "Markdown typed by hand becomes what it means",
        arguments: [
            ("# Title\nWords", "# Title\n\nWords"), ("- a\nb\n\nc", "- a\n- b\n\nc"), ("1. a\nb", "1. a\n2. b"),
            ("[ ] a\nb", "- [ ] a\n- [ ] b"), ("[x] a", "- [x] a"), ("> a", "> a"), ("```ts\na\nb", "```ts\na\nb\n```"),
            ("a **b** c", "a **b** c"), ("a *b* `c` ~~d~~ e", "a *b* `c` ~~d~~ e"), ("---a", "---\n\na"),
            ("see https://a.dev now", "see https://a.dev now"), ("2 * 3 * 4", "2 * 3 * 4"),
        ])
    func rules(_ typed: String, _ expected: String) {
        var draft = draft("")
        type(typed, into: &draft)
        #expect(written(draft) == expected)
    }

    @Test("a mark is off after its words")
    func pairs() {
        var draft = draft("")
        type("**b** c", into: &draft)
        #expect(draft.current.text.runs.map(\.style.marks) == [.bold, []])
    }

    @Test("three Returns leave code, and one in an empty item leaves the list")
    func leaves() {
        var code = draft("```\na\n```")
        type("\n\n\nb", into: &code)
        #expect(written(code) == "```\na\n```\n\nb")
        var list = draft("- a")
        type("\n\nb", into: &list)
        #expect(written(list) == "- a\n\nb")
    }

    @Test("Return in the middle splits a block, and Backspace joins it again")
    func splits() {
        var draft = draft("- [x] ab", 0, 1)
        draft.breakBlock()
        #expect(written(draft) == "- [x] a\n- [ ] b")
        draft.deleteBackward(from: draft.caret)
        #expect(written(draft) == "- [x] ab")
        #expect(draft.caret == NRichSpot(block: 0, offset: 1))
    }

    @Test("Backspace at the start leaves a list or a quote, then the block before gets the words")
    func backspace() {
        var list = draft("a\n\n- b", 1, 0)
        list.deleteBackward(from: list.caret)
        #expect(written(list) == "a\n\nb")
        list.deleteBackward(from: list.caret)
        #expect(written(list) == "ab")
        var quote = draft("> a", 0, 0)
        quote.deleteBackward(from: quote.caret)
        #expect(written(quote) == "a")
    }

    @Test("items go a level deeper and back, with what is under them")
    func levels() {
        var draft = draft("- a\n- b\n- c", 1)
        draft.shiftItems(deeper: true)
        #expect(written(draft) == "- a\n  - b\n- c")
        draft.shiftItems(deeper: false)
        #expect(written(draft) == "- a\n- b\n- c")
        draft.place(0, 0)
        draft.shiftItems(deeper: true)
        #expect(written(draft) == "- a\n- b\n- c")
        var nested = self.draft("- a\n  - b\n  - c", 1)
        nested.shiftItems(deeper: false)
        #expect(written(nested) == "- a\n- b\n  - c")
    }

    @Test("lists change their kind and end")
    func lists() {
        var draft = draft("a\n\nb")
        draft.selection = draft.all
        draft.run(.bullet)
        #expect(written(draft) == "- a\n- b")
        draft.run(.ordered)
        #expect(written(draft) == "1. a\n2. b")
        draft.run(.task)
        #expect(written(draft) == "- [ ] a\n- [ ] b")
        draft.run(.task)
        #expect(written(draft) == "a\n\nb")
        draft.run(.quote)
        #expect(written(draft) == "> a\n>\n> b")
        draft.run(.quote)
        #expect(written(draft) == "a\n\nb")
    }

    @Test("formats of words turn on, and off when all of them have it")
    func words() {
        var draft = draft("one two", 0, 0)
        draft.selection.head = NRichSpot(block: 0, offset: 3)
        draft.run(.bold)
        #expect(written(draft) == "**one** two")
        draft.run(.code)
        #expect(written(draft) == "`one` two")
        draft.run(.code)
        draft.toggleLink("https://a.dev")
        #expect(written(draft) == "[one](https://a.dev) two")
        draft.toggleLink("")
        #expect(written(draft) == "one two")
        draft.run(.heading2)
        #expect(written(draft) == "## one two")
        draft.run(.paragraph)
        #expect(written(draft) == "one two")
    }

    @Test("a table has its cells, and Tab after the last makes a row")
    func tables() {
        var draft = draft("")
        draft.run(.table)
        #expect(draft.document.blocks.count == 9)
        type("a", into: &draft)
        draft.place(8, 0)
        draft.moveCell(down: false)
        #expect(draft.document.blocks.count == 12)
        #expect(draft.caret.block == 9)
        #expect(written(draft).hasPrefix("| a |  |  |\n| --- | --- | --- |"))
        draft.selection = NRichSelection(anchor: NRichSpot(block: 0, offset: 0), head: NRichSpot(block: 4, offset: 0))
        draft.deleteSelection()
        #expect(draft.document.blocks.count == 12)
    }

    @Test("a selection over blocks leaves one, and pasted lines are paragraphs")
    func selections() {
        var draft = draft("one\n\n- two\n- three")
        draft.selection = NRichSelection(anchor: NRichSpot(block: 0, offset: 1), head: NRichSpot(block: 2, offset: 2))
        draft.deleteSelection()
        #expect(written(draft) == "oree")
        draft.paste("X\nY")
        #expect(written(draft) == "oX\n\nYree")
        draft.selection = NRichSelection(anchor: NRichSpot(block: 0, offset: 0), head: NRichSpot(block: 0, offset: 2))
        draft.paste("https://a.dev")
        #expect(written(draft) == "[oX](https://a.dev)\n\nYree")
    }

    @Test("the arrows step over a letter of several units and a whole tag")
    func moves() {
        let draft = draft("a😀 <kbd>K</kbd>")
        #expect(draft.next(NRichSpot(block: 0, offset: 1), by: .character).offset == 3)
        #expect(draft.next(NRichSpot(block: 0, offset: 4), by: .character).offset == 9)
        #expect(draft.previous(NRichSpot(block: 0, offset: 9), by: .character).offset == 4)
        #expect(draft.settled(NRichSpot(block: 0, offset: 5)).offset == 4)
        #expect(draft.spot(draft.index(NRichSpot(block: 0, offset: 3))) == NRichSpot(block: 0, offset: 3))
    }
}

/// The page, and where the caret is on it.
@Suite("MarkdownEditor page")
@MainActor
struct MarkdownEditorPageTests {
    private func geometry(_ text: String, width: CGFloat = 500) -> NRichGeometry {
        let document = NRichReader.read(text).document
        let context = NLinkContext(documentPath: "/repo/a.md", rootPath: "/repo") { $0.hasPrefix("/repo/") }
        let boxes = NRichBoxes()
        let page = boxes.page(document, media: NMarkdownMedia(context: context, files: [:], diagrams: [:]))
        return NRichGeometry(
            sheet: page.sheet(width: width, turned: []), document: document, blocks: boxes.blocks)
    }

    private func spot(_ block: Int, _ offset: Int) -> NRichSpot { NRichSpot(block: block, offset: offset) }

    @Test("the caret starts at the column and moves with the words")
    func caret() throws {
        let geometry = geometry("one two\n\nthree")
        let first = try #require(geometry.caret(spot(0, 0)))
        let later = try #require(geometry.caret(spot(0, 4)))
        #expect(first.minX == 32)
        #expect(later.minX > first.minX)
        #expect(geometry.spot(at: CGPoint(x: later.minX + 0.5, y: later.midY)) == spot(0, 4))
        #expect(geometry.spot(from: spot(0, 0), x: first.minX, down: true) == spot(1, 0))
        #expect(geometry.spot(from: spot(0, 0), x: first.minX, down: false) == nil)
    }

    @Test("an empty block and the line after a newline have a place")
    func empty() throws {
        #expect(geometry("").caret(spot(0, 0))?.minX == 32)
        let code = geometry("```\na\n\n```")
        let (first, last) = (try #require(code.caret(spot(0, 0))), try #require(code.caret(spot(0, 2))))
        #expect(last.minY > first.minY)
        #expect(last.minX == first.minX)
    }

    @Test("a row's ends are its own, and code scrolls to its caret")
    func rows() throws {
        let code = geometry("```\none\n\(String(repeating: "x", count: 200))\n```", width: 300)
        #expect(code.ends(spot(0, 1)).last == spot(0, 3))
        #expect(code.reveal(spot(0, 204)))
        #expect(try #require(code.caret(spot(0, 204))).minX < 300)
    }

    @Test("a task's box is in the indent, and a remote image is a box of its own")
    func boxes() throws {
        let sheet = geometry("- [ ] a ![b](https://a.dev/b.png)").sheet
        let box = try #require(sheet.presses.first)
        #expect(abs(box.rect.minX - 32) < 0.01)
        #expect(box.rect.width == CGFloat(NCheckboxBox.side))
        #expect(sheet.pending.isEmpty)
    }

    @Test("selected words are marked in the page's text")
    func marks() {
        let geometry = geometry("one\n\ntwo")
        let marks = geometry.marks(NRichSelection(anchor: spot(0, 1), head: spot(1, 2)))
        #expect(marks.selected.map { geometry.sheet.string($0) } == "ne\ntw")
        #expect(geometry.marks(NRichSelection(spot(0, 1))).selected == nil)
    }
}
