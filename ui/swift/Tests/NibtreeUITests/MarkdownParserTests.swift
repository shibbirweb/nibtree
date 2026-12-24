import Testing

@testable import NibtreeUI

/// The HTML ui/web's markdown-it writes for the same text (`html` and `linkify` on, with logic/markdownTasks.ts).
@Suite("Markdown parser")
struct MarkdownParserTests {
    private func html(_ lines: String...) -> String {
        NMarkdownDocument.html(lines.joined(separator: "\n"))
    }

    @Test("task items become boxes that know their source line")
    func tasks() {
        let page = html("Intro", "", "- [x] Cart", "- [ ] Checkout", "")
        #expect(page.contains("<ul class=\"contains-task-list\">"))
        #expect(
            page.contains(
                "<li class=\"task-list-item\"><input type=\"checkbox\" class=\"task-list-item-checkbox\" "
                    + "data-task-line=\"2\" checked> Cart</li>"))
        #expect(page.contains("data-task-line=\"3\"> Checkout"))
    }

    @Test("plain items and brackets elsewhere are left alone")
    func noTasks() {
        let page = html("- plain", "- [link](x)", "", "[x] not in a list", "")
        #expect(!page.contains("checkbox"))
        #expect(page.contains("<p>[x] not in a list</p>"))
        #expect(html("- outer", "  - [ ] inner").contains("<ul>\n<li>outer\n<ul class=\"contains-task-list\">"))
    }

    @Test("headings, with marks or underlined, and rules")
    func headings() {
        #expect(html("# One #", "Two", "===", "Three", "---") == "<h1>One</h1>\n<h1>Two</h1>\n<h2>Three</h2>\n")
        #expect(html("####### Seven") == "<p>####### Seven</p>\n")
        #expect(html("* * *") == "<hr>\n")
    }

    @Test("emphasis pairs its marks")
    func emphasis() {
        #expect(html("*a* **b** ***c*** ~~d~~") ==
            "<p><em>a</em> <strong>b</strong> <em><strong>c</strong></em> <s>d</s></p>\n")
        #expect(html("snake_case_name and 2 * 3 * 4") == "<p>snake_case_name and 2 * 3 * 4</p>\n")
        #expect(html("**open") == "<p>**open</p>\n")
    }

    @Test("code keeps its marks and its indent")
    func code() {
        #expect(html("`` a`b ``") == "<p><code>a`b</code></p>\n")
        #expect(html("```ts", "a < b", "```") == "<pre><code class=\"language-ts\">a &lt; b\n</code></pre>\n")
        #expect(html("    one", "", "      two") == "<pre><code>one\n\n  two\n</code></pre>\n")
        #expect(html("~~~", "open") == "<pre><code>open</code></pre>\n")
    }

    @Test("lists: tight, loose, numbered and in each other")
    func lists() {
        #expect(html("- a", "- b") == "<ul>\n<li>a</li>\n<li>b</li>\n</ul>\n")
        #expect(html("- a", "", "- b") == "<ul>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n</ul>\n")
        #expect(html("8. a", "9. b") == "<ol start=\"8\">\n<li>a</li>\n<li>b</li>\n</ol>\n")
        #expect(html("- a", "  - b", "- c")
            == "<ul>\n<li>a\n<ul>\n<li>b</li>\n</ul>\n</li>\n<li>c</li>\n</ul>\n")
        #expect(html("Words", "2. not a list") == "<p>Words\n2. not a list</p>\n")
    }

    @Test("quotes hold blocks, and a loose line goes on their paragraph")
    func quotes() {
        #expect(html("> a", "b", "", "c") == "<blockquote>\n<p>a\nb</p>\n</blockquote>\n<p>c</p>\n")
        #expect(html("> - a", "> - b") == "<blockquote>\n<ul>\n<li>a</li>\n<li>b</li>\n</ul>\n</blockquote>\n")
        #expect(html("> > a") == "<blockquote>\n<blockquote>\n<p>a</p>\n</blockquote>\n</blockquote>\n")
    }

    @Test("tables: alignment, bars in cells and missing cells")
    func tables() {
        let page = html("| a | b |", "| --- | --: |", "| x\\|y |", "", "z")
        #expect(page.contains("<th>a</th>\n<th style=\"text-align:right\">b</th>"))
        #expect(page.contains("<td>x|y</td>\n<td style=\"text-align:right\"></td>"))
        #expect(page.hasSuffix("</table>\n<p>z</p>\n"))
        #expect(html("a | b", "- | - | -") == "<p>a | b</p>\n<ul>\n<li>| - | -</li>\n</ul>\n")
    }

    @Test("links: with a title, by name, in brackets and bare")
    func links() {
        #expect(html("[a](/b \"c\")") == "<p><a href=\"/b\" title=\"c\">a</a></p>\n")
        #expect(html("[a][B] and [b]", "", "[b]: <x y>") ==
            "<p><a href=\"x%20y\">a</a> and <a href=\"x%20y\">b</a></p>\n")
        #expect(html("<https://a.b>") == "<p><a href=\"https://a.b\">https://a.b</a></p>\n")
        #expect(html("See https://a.b/c.") == "<p>See <a href=\"https://a.b/c\">https://a.b/c</a>.</p>\n")
        #expect(html("mail ada@example.com") ==
            "<p>mail <a href=\"mailto:ada@example.com\">ada@example.com</a></p>\n")
        #expect(html("README.md and a.com") == "<p>README.md and a.com</p>\n")
        #expect(html("[a](javascript:b)") == "<p>[a](javascript:b)</p>\n")
        #expect(html("![a *b*](c.png)") == "<p><img src=\"c.png\" alt=\"a b\"></p>\n")
    }

    @Test("line breaks, escapes and named characters")
    func words() {
        #expect(html("a  ", "b\\", "c", "d") == "<p>a<br>\nb<br>\nc\nd</p>\n")
        #expect(html("\\*a\\* \\q &copy; &#65; &nope;") == "<p>*a* \\q \u{A9} A &amp;nope;</p>\n")
    }

    @Test("raw HTML goes through")
    func markup() {
        #expect(html("<div>", "*a*", "</div>", "", "b <i>c</i>") == "<div>\n*a*\n</div>\n<p>b <i>c</i></p>\n")
    }

    @Test("unfinished text of any kind still ends")
    func edges() {
        let texts = [
            "", "\n\n", "[", "![", "[a](", "[a]: ", "`", "***", "> ", "-", "1.", "|", "| a |\n|", "<", "<a", "&", "\\",
            "~~~", "~~a~", "- [ ]", "\t", "a\n\tb", ">\t- a", "[a]:\n[b]: c \"d", "<!--", "\u{1F600}*a*\u{1F600}",
        ]
        for text in texts {
            _ = NHTMLReader.read(NMarkdownDocument.html(text))
        }
        #expect(NMarkdownDocument.html("").isEmpty)
    }
}
