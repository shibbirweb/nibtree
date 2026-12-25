import Testing

@testable import NibtreeUI

/// The colors CodeMirror's parsers and `classHighlighter` give the languages only an editor has.
@Suite("CodeLanguage")
struct CodeLanguageTests {
    /// The ink of the first `word` in `source`, after `lead` when it is given.
    private func ink(
        _ word: String, after lead: String = "", _ source: String, _ language: NCodeLanguage
    ) -> NCodeInk? {
        let sheet = NCodeSheet(source)
        let inks = NCodeHighlight.inks(source, of: language)
        return sheet.find(lead + word, in: 0..<sheet.text.count).map { inks[$0 + lead.utf16.count] }
    }

    @Test("nothing breaks on empty or unfinished code")
    func edges() {
        let broken = [
            "", "{", "}", ")", "]", "=>", "\"", "'", "\"\"\"a", "f\"{", "f\"{a:", "f\"{}\"", "r#\"", "b'", "/*", "//",
            "#", "#[", "#![", "@", "fn", "fn a(", "fn a<", "let", "let x:", "impl", "struct A {", "enum A {",
            "match a {", "match a { b", "|", "||", "|a", "a!", "a!(", "a::<", "use a::{", "pub(", "where", "for",
            "if", "a as", "<", ">", "&", "\\", "'a", "1.", "1..", "-", "macro_rules! a", "def", "class", "import",
            "from .", "{\"a\":", "tru", "@media (", "a { b: (", "const", "static", "type", "_", "a.", "..", "é",
        ]
        for source in broken {
            for language in NCodeLanguage.allCases {
                #expect(NCodeHighlight.inks(source, of: language).count == source.utf16.count)
            }
        }
    }

    @Test("JSON's names, texts, numbers and words")
    func json() {
        let source = "{\"name\": \"text\", \"n\": -1.5e+3, \"b\": true, \"z\": null}"
        #expect(ink("\"name\"", source, .json) == .property)
        #expect(ink("\"text\"", source, .json) == .string)
        #expect(ink("-1.5e+3", source, .json) == .number)
        #expect(ink("3", source, .json) == .number)
        #expect(ink("true", source, .json) == .constant)
        #expect(ink("null", source, .json) == .keyword)
        #expect(ink("{", source, .json) == .plain)
    }

    @Test("a style sheet of its own")
    func css() {
        let source = ".a { color: red; }"
        #expect(ink("a", source, .css) == .type)
        #expect(ink("color", source, .css) == .property)
        #expect(ink("red", source, .css) == .constant)
    }

    @Test("Python's words, names and signs")
    func python() {
        let source = "@app.route\nasync def load(self, *names, **rest) -> int:\n    return self.size * 2  # twice\n"
        #expect(ink("@", source, .python) == .meta)
        #expect(ink("route", source, .python) == .plain)
        #expect(ink("def", source, .python) == .keyword)
        #expect(ink("load", source, .python) == .function)
        #expect(ink("self", source, .python) == .plain)
        #expect(ink("*names", source, .python) == .keyword)
        #expect(ink("**rest", source, .python) == .keyword)
        #expect(ink("size", source, .python) == .property)
        #expect(ink("* 2", source, .python) == .symbol)
        #expect(ink("2", source, .python) == .number)
        #expect(ink("# twice", source, .python) == .comment)
        #expect(ink("Order", "class Order(Base): pass", .python) == .type)
        #expect(ink("None", "x = None", .python) == .keyword)
        #expect(ink("True", "x = True", .python) == .constant)
        #expect(ink("path", "import os.path", .python) == .plain)
    }

    @Test("Python's strings, with values in format strings, and match")
    func pythonStrings() {
        let source = "a = f\"n {total + 1:.2f} {{x}} {name!r}\"\nb = '''one\ntwo'''"
        #expect(ink("n ", source, .python) == .string)
        #expect(ink("total", source, .python) == .plain)
        #expect(ink("1", source, .python) == .number)
        #expect(ink(":.2f", source, .python) == .keyword)
        #expect(ink("x", source, .python) == .string)
        #expect(ink("!r", source, .python) == .keyword)
        #expect(ink("two", source, .python) == .string)
        #expect(ink("match", "match value:\n    case 1:\n        pass", .python) == .keyword)
        #expect(ink("match", "match = 1", .python) == .plain)
    }

    @Test("Rust's items and types")
    func rustItems() {
        let source = """
            use std::collections::HashMap;
            #[derive(Debug)]
            pub struct Order<'a> { pub total: f64, name: &'a str }
            impl Order<'_> {
                pub async fn add(&mut self, count: u32) -> Option<u8> { None }
            }
            """
        #expect(ink("std", source, .rust) == .type)
        #expect(ink("HashMap", source, .rust) == .function)
        #expect(ink("derive", source, .rust) == .meta)
        #expect(ink("Order", source, .rust) == .type)
        #expect(ink("total", source, .rust) == .property)
        #expect(ink("f64", source, .rust) == .type)
        #expect(ink("name", source, .rust) == .property)
        #expect(ink("impl", source, .rust) == .keyword)
        #expect(ink("add", source, .rust) == .function)
        #expect(ink("count", source, .rust) == .function)
        #expect(ink("Option", source, .rust) == .type)
        #expect(ink("None", source, .rust) == .plain)
    }

    @Test("Rust's expressions, patterns and macros")
    func rustExpressions() {
        let source = """
            fn main() {
                let size: usize = items.len() as usize * 2;
                if size > 1 && ready { println!("n {}", size); }
                let point = Point { x: 1, y };
                match first { Some(one) => Kind::Good, _ => { return; } }
                'outer: for c in list { let d = 'c'; break 'outer; }
                let twice = |value| value + 1;
            }
            """
        #expect(ink("size", source, .rust) == .function)
        #expect(ink("usize", source, .rust) == .type)
        #expect(ink("items", source, .rust) == .plain)
        #expect(ink("len", source, .rust) == .property)
        #expect(ink("* 2", source, .rust) == .symbol)
        #expect(ink("ready", source, .rust) == .plain)
        #expect(ink("println", source, .rust) == .function)
        #expect(ink("\"n {}\"", source, .rust) == .string)
        #expect(ink("Point", source, .rust) == .type)
        #expect(ink("x", source, .rust) == .property)
        #expect(ink("Some", source, .rust) == .type)
        #expect(ink("one", source, .rust) == .function)
        #expect(ink("Kind", source, .rust) == .type)
        #expect(ink("Good", source, .rust) == .plain)
        #expect(ink("'outer", source, .rust) == .property)
        #expect(ink("c", after: "for ", source, .rust) == .function)
        #expect(ink("'c'", source, .rust) == .string)
        #expect(ink("value", source, .rust) == .function)
        #expect(ink("value", after: "| ", source, .rust) == .plain)
    }
}
