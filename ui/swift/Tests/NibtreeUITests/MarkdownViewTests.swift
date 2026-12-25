import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// How MarkdownView cleans its HTML, and where markdown.css puts its blocks.
@Suite("MarkdownView")
@MainActor
struct MarkdownViewTests {
    private func page(_ lines: String..., variant: NMarkdownView.Variant = .document) -> NMarkdownPage {
        NMarkdownPage(html: NMarkdownDocument.html(lines.joined(separator: "\n")), variant: variant)
    }

    private func sheet(_ lines: String..., width: CGFloat = 500) -> NMarkdownSheet {
        NMarkdownPage(html: NMarkdownDocument.html(lines.joined(separator: "\n")), variant: .document)
            .sheet(width: width, turned: [])
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.05
    }

    /// A line of a document's words: 14 points at 1.6.
    private let line: CGFloat = 22.39
    /// The page's padding above and below.
    private let padding: CGFloat = 68

    @Test("scripts, handlers and addresses that run code are dropped")
    func cleans() {
        let nodes = NHTMLReader.read("<p onclick=\"a()\">b<script>c</script><a href=\"java&#115;cript:d\">e</a></p>")
        let link = NHTMLElement(tag: "a", children: [.text("e")])
        #expect(nodes == [.element(NHTMLElement(tag: "p", children: [.text("b"), .element(link)]))])
    }

    @Test("tags left open are closed like a browser does")
    func closes() {
        let item = { (text: String) in NHTMLNode.element(NHTMLElement(tag: "li", children: [.text(text)])) }
        #expect(
            NHTMLReader.read("<ul><li>a<li>b</ul>")
                == [.element(NHTMLElement(tag: "ul", children: [item("a"), item("b")]))])
        #expect(NHTMLReader.read("a < b") == [.text("a < b")])
    }

    @Test("a page is its lines, margins and padding")
    func heights() {
        #expect(near(sheet("").size.height, padding))
        #expect(near(sheet("one").size.height, padding + line + 16))
        #expect(near(sheet("one", "", "two").size.height, padding + 2 * line + 32))
    }

    @Test("a big heading has a line under it and joins its margin with the text before")
    func headings() {
        let size: CGFloat = 28
        let heading = size * 1.25 + 0.3 * size + 1
        #expect(near(sheet("# One").size.height, padding + 24 + heading + 16))
        #expect(near(sheet("one", "", "# Two").size.height, padding + line + 24 + heading + 16))
    }

    @Test("items are a quarter of a line apart, and a list keeps its margin under it")
    func lists() {
        #expect(near(sheet("- a", "- b").size.height, padding + 2 * line + 3.5 + 16))
        // markdown.css's `:is(...)` weighs more than its `li > ul`, so a nested list keeps its 16 points too.
        #expect(near(sheet("- a", "  - b", "- c").size.height, padding + 3 * line + 16 + 16))
    }

    @Test("a document stops growing at 920 points and stays in the middle")
    func centered() {
        let wide = sheet("one", width: 1000)
        #expect(wide.size.width == 1000)
        #expect(near(wide.words.first?.left ?? 0, 72))
    }

    @Test("words wrap, and one wider than the page breaks inside")
    func wraps() {
        #expect(sheet("one two three four five six seven", width: 140).words.count > 2)
        #expect(sheet(String(repeating: "a", count: 60), width: 200).words.count > 1)
    }

    @Test("a table's columns share the room, never below their longest word")
    func columns() {
        #expect(NMarkdownFlow.columns(least: [10, 10], most: [40, 60], room: 200) == [40, 60])
        #expect(NMarkdownFlow.columns(least: [10, 10], most: [100, 300], room: 200) == [50, 150])
        #expect(NMarkdownFlow.columns(least: [80, 10], most: [100, 300], room: 200) == [80, 120])
        #expect(NMarkdownFlow.columns(least: [80, 90], most: [100, 300], room: 100) == [80, 90])
    }

    @Test("a block wider than the page gets a sheet of its own")
    func wides() {
        let code = String(repeating: "wide ", count: 60)
        #expect(sheet("```", code, "```").wides.count == 1)
        #expect(sheet("```", "short", "```").wides.isEmpty)
    }

    @Test("clicks find the task's line and the link's address")
    func clicks() throws {
        let page = page("- [ ] a", "- [x] b", "", "[c](https://d.e)")
        let sheet = page.sheet(width: 500, turned: [])
        #expect(sheet.presses.count == 2)
        let box = try #require(sheet.presses.last?.rect)
        guard case .task(let line) = sheet.press(at: CGPoint(x: box.midX, y: box.midY)) else {
            Issue.record("no task there")
            return
        }
        #expect(line == 1)
        let word = try #require(sheet.words.first { $0.link != nil })
        let link = try #require(sheet.link(at: CGPoint(x: word.left + 1, y: word.top + 1)))
        #expect(page.links[link] == "https://d.e")
    }

    @Test("a fold shows its words once it is turned")
    func folds() {
        let page = page("<details><summary>More</summary>", "", "Hidden", "", "</details>")
        let closed = page.sheet(width: 500, turned: []).size.height
        #expect(near(page.sheet(width: 500, turned: [0]).size.height, closed + line))
    }

    @Test("selecting takes the text between two points")
    func selects() throws {
        let sheet = sheet("one two")
        let word = try #require(sheet.words.first)
        let start = try #require(sheet.position(at: CGPoint(x: word.left, y: word.top + 5)))
        let end = try #require(sheet.position(at: CGPoint(x: 499, y: word.top + 5)))
        #expect(sheet.string(start..<end) == "one two")
        #expect(sheet.word(at: start) == 0..<3)
    }

    @Test("release notes are smaller and have no padding")
    func notes() {
        let notes = page("one", variant: .notes).sheet(width: 300, turned: [])
        #expect(near(notes.size.height, GMFontSize.ui * 1.55 + 8))
    }
}
