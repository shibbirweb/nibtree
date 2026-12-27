import Testing

@testable import NibtreeKit

/// The cases of `indentDetect.test.ts`, what the status bar says, and the languages of files.
@Suite("Indentation and languages")
struct IndentStyleTests {
    private func found(_ text: String, mostLines: Int = IndentStyle.mostLines) -> String? {
        IndentStyle.detected(in: text, mostLines: mostLines).map { $0.usesTabs ? "tabs" : "\($0.size ?? 0)" }
    }

    @Test("two and four spaces, and tabs")
    func usual() {
        let two = "function a() {\n  if (b) {\n    c();\n  }\n}\n\nclass D {\n  e() {\n    return 1;\n  }\n}"
        #expect(found(two) == "2")
        #expect(found(two.replacing("  ", with: "    ")) == "4")
        #expect(found("func a() {\n\tif b {\n\t\tc()\n\t}\n}") == "tabs")
    }

    @Test("goes with most lines, and counts only steps that go deeper")
    func most() {
        #expect(found("a {\n\tb\n\tc\n\td\n  e\n}") == "tabs")
        #expect(found("a {\n  b\n  c\n\td\n}") == "2")
        #expect(found("a:\n  b:\n    c:\n      d: 1\ne: 2\nf:\n  g: 3") == "2")
        let class4 = "class A {\n    /**\n     * Doc.\n     */\n\n      \n    run(first,\n"
            + "                second) {\n        go();\n    }\n}"
        #expect(found(class4) == "4")
    }

    @Test("nothing to follow, a tie, and only the first lines")
    func edges() {
        #expect(found("") == nil)
        #expect(found("a\nb\n\nc") == nil)
        #expect(found("/*\n * a\n */") == nil)
        #expect(found("a\n  b\nc\n    d") == "2")
        let text = (["a", "  b"] + (0..<20).map { $0 % 2 == 1 ? "    x" : "y" }).joined(separator: "\n")
        #expect(found(text, mostLines: 2) == "2")
        #expect(found(text) == "4")
    }

    @Test("the settings decide without Detect indentation or without an answer")
    func settings() {
        var preferences = Preferences()
        preferences[Preferences.tabSize] = 8
        #expect(IndentStyle(of: "a\n  b", preferences).text == "Spaces: 2")
        #expect(IndentStyle(of: "a", preferences).text == "Spaces: 8")
        #expect(IndentStyle(of: "a\n\tb", preferences).text == "Tab Size: 8")
        #expect(IndentStyle(of: "a\n\tb", preferences).isDetected)
        preferences[Preferences.detectIndentation] = false
        #expect(IndentStyle(of: "a\n  b", preferences) == IndentStyle(size: 8))
    }

    @Test("the caret and the selection in words")
    func place() {
        #expect(EditorPlace(line: 3, column: 2).text == "Ln 3, Col 2")
        let lines = EditorPlace(line: 3, column: 2, selected: 8, selectedLines: 3)
        #expect(lines.text == "Ln 3, Col 2 (8 selected, 3 lines)")
        #expect(EditorPlace(line: 1, column: 5, selected: 4, selectedLines: 1).text == "Ln 1, Col 5 (4 selected)")
    }

    @Test("languages by name and ending")
    func languages() {
        let names = [
            "/w/a.ts": "TypeScript", "/w/A.TSX": "TypeScript JSX", "/w/Dockerfile.dev": "Dockerfile",
            "/w/Gemfile": "Ruby", "/w/.bashrc": "Shell Script", "/w/a.b/noending": "Plain Text",
            "/w/x.zzz": "Plain Text",
            "/w/a.c": "C", "untitled:abc": "Plain Text",
        ]
        for (path, name) in names {
            #expect(FileLanguage.name(of: path) == name, "\(path)")
        }
        #expect(FileLanguage.grammar(of: "/w/a.vue") == .html)
        let grammars: [(String, FileLanguage.Grammar?)] = [
            ("a.php", .php), ("a.YML", .yaml), ("a.yaml", .yaml), ("a.sql", .sql), ("a.go", .go), ("A.java", .java),
            ("a.svg", .xml), ("Info.plist", .xml), ("a.h", .cpp), ("a.c", .cpp), ("a.hpp", .cpp), ("a.bat", nil),
            ("a.kts", .kotlin), ("A.cs", .csharp), ("a.swift", .swift), ("Rakefile", .ruby), ("a.gemspec", .ruby),
            (".zshrc", .shell), ("a.bash", .shell), ("Cargo.toml", .toml), ("Containerfile", .dockerfile),
            ("Dockerfile.dev", .dockerfile), ("A.TSX", .tsx), ("a.jsx", .javascript), ("a.cts", .typescript),
        ]
        for (name, grammar) in grammars {
            #expect(FileLanguage.grammar(of: "/w/" + name) == grammar, "\(name)")
        }
        #expect(FileLanguage.isMarkdown("/w/README.MD") && !FileLanguage.isMarkdown("/w/.md"))
        #expect(FileLanguage.isMedia("/w/a.PNG") && !FileLanguage.isMedia("/w/a.svg"))
    }
}
