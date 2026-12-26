import NibtreeCode
import Testing

@testable import NibtreeUI

/// The colors CodeMirror's parsers and `classHighlighter` give code on the web.
@Suite("CodeHighlight")
struct CodeHighlightTests {
    /// The first ink of `word` in the highlighted `source`; nil when the source does not have it.
    private func ink(_ word: String, _ source: String, _ language: NCodeView.Language) -> NCodeInk? {
        let inks = NCodeHighlight.inks(source, language: language)
        return NCodeSheet(source).find(word, in: 0..<source.utf16.count).map { inks[$0] }
    }

    @Test("plain text has no colors, and nothing breaks on empty or unfinished code")
    func edges() {
        #expect(NCodeHighlight.inks("let a", language: .plain).allSatisfy { $0 == .plain })
        let broken = [
            "", "{", "}", ")", "`${", "`${a", "\"", "/*", "a <", "class", "import {", "<", "</", "<a b=", "<a b='",
            "<style>a{b:", "[", "![", "**", "```", "# ", "<!--", "\\", "((((", "a ? b :", "x: ", "@", "=>",
        ]
        for source in broken {
            for language in NCodeView.Language.allCases {
                #expect(NCodeHighlight.inks(source, language: language).count == source.utf16.count)
            }
        }
    }

    @Test("a script's words, literals and signs")
    func script() {
        let source = "const total = count + 12; // note\nreturn \"text\";"
        #expect(ink("const", source, .js) == .keyword)
        #expect(ink("total", source, .js) == .function)
        #expect(ink("count", source, .js) == .plain)
        #expect(ink("+", source, .js) == .symbol)
        #expect(ink("12", source, .js) == .number)
        #expect(ink("// note", source, .js) == .comment)
        #expect(ink("\"text\"", source, .js) == .string)
    }

    @Test("members, calls and object keys")
    func members() {
        let source = "store.status?.files.map((file) => ({ name: file, short }));"
        #expect(ink("store", source, .ts) == .plain)
        #expect(ink("status", source, .ts) == .property)
        #expect(ink("file)", source, .ts) == .function)
        #expect(ink("name", source, .ts) == .property)
        #expect(ink("short", source, .ts) == .property)
    }

    @Test("types are colored in TypeScript")
    func types() {
        let source = "function read<T>(path: string, items?: Map<Key, T>): void {}"
        #expect(ink("read", source, .ts) == .function)
        #expect(ink("path", source, .ts) == .function)
        #expect(ink("string", source, .ts) == .type)
        #expect(ink("Map", source, .ts) == .type)
        #expect(ink("Key", source, .ts) == .type)
        #expect(ink("void", source, .ts) == .keyword)
        let alias = "interface Change extends Base { readonly kind?: \"a\" | null }"
        #expect(ink("interface", alias, .ts) == .keyword)
        #expect(ink("Change", alias, .ts) == .type)
        #expect(ink("readonly", alias, .ts) == .keyword)
        #expect(ink("kind", alias, .ts) == .property)
        #expect(ink("|", alias, .ts) == .symbol)
    }

    @Test("a smaller-than sign is not a type list, and a condition's colon is not a return type")
    func ambiguous() {
        #expect(ink("limit", "if (a < limit && b > c) {}", .ts) == .plain)
        #expect(ink("other", "const x = a ? (b) : other;", .ts) == .plain)
        #expect(ink("yes", "const x = y as Name ? yes : no;", .ts) == .plain)
    }

    @Test("a template's text is a string and its expressions are code")
    func templates() {
        let source = "`one ${name.first} two`"
        #expect(ink("one", source, .js) == .string)
        #expect(ink("name", source, .js) == .plain)
        #expect(ink("first", source, .js) == .property)
        #expect(ink("two", source, .js) == .string)
    }

    @Test("a slash is a division after an operand and a regular expression before one")
    func slashes() {
        #expect(ink("/ b", "a / b / c", .js) == .symbol)
        #expect(ink("/b/g", "x = /b/g", .js) == .string)
    }

    @Test("a page's tags, attributes, scripts and styles")
    func markup() {
        let source = """
            <p class="wide">a &amp; b</p></div>
            <script lang="ts">let n: Count = 1;</script>
            <style>.box { color: red; width: 4px }</style>
            """
        #expect(ink("p class", source, .html) == .tag)
        #expect(ink("class", source, .html) == .attribute)
        #expect(ink("\"wide\"", source, .html) == .string)
        #expect(ink("&amp;", source, .html) == .string)
        #expect(ink("div", source, .html) == .invalid)
        #expect(ink("Count", source, .svelte) == .type)
        #expect(ink("box", source, .html) == .type)
        #expect(ink("color", source, .html) == .property)
        #expect(ink("red", source, .html) == .constant)
        #expect(ink("4px", source, .html) == .number)
        #expect(ink("px", source, .html) == .keyword)
    }

    @Test("Markdown's headings, emphasis, links and code")
    func markdown() {
        let source = "# Title\n\nA *soft* and **loud** [word](https://a.b) `x*y*`\n\n```ts\nlet a\n```\n"
        #expect(ink("#", source, .md) == NCodeInk(tone: .meta, bold: true))
        #expect(ink("Title", source, .md) == NCodeInk(bold: true))
        #expect(ink("soft", source, .md) == NCodeInk(italic: true))
        #expect(ink("loud", source, .md) == NCodeInk(bold: true))
        #expect(ink("word", source, .md) == NCodeInk(underline: true))
        #expect(ink("[", source, .md) == NCodeInk(tone: .meta, underline: true))
        #expect(ink("y*", source, .md) == .plain)
        #expect(ink("ts", source, .md) == .property)
        #expect(ink("let", source, .md) == .plain)
    }

    @Test("Markdown's underlined headings, lists and quotes")
    func blocks() {
        let source = "Title\n---\n\n- item\n> quote\n\n1. one"
        #expect(ink("Title", source, .md) == NCodeInk(bold: true))
        #expect(ink("- item", source, .md) == .meta)
        #expect(ink("item", source, .md) == .plain)
        #expect(ink(">", source, .md) == .meta)
        #expect(ink("1.", source, .md) == .meta)
    }
}
