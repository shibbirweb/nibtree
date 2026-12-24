import Testing

@testable import NibtreeUI

/// ui/web's richSync.test.ts: one small edit, and front matter kept apart.
@Suite("MarkdownEditor edits")
struct MarkdownEditorEditTests {
    @Test("only what is between the common start and end is replaced")
    func between() {
        let (before, after) = ("# Title\n\n* one\n* two\n", "# Title\n\n* one\n* three\n")
        let edit = NSourceEdit(from: before, to: after)
        #expect(edit == NSourceEdit(from: 18, to: 20, insert: "hree"))
        #expect(edit?.applied(to: before) == after)
        #expect(NSourceEdit(from: "same", to: "same") == nil)
        #expect(NSourceEdit(from: "", to: "new") == NSourceEdit(from: 0, to: 0, insert: "new"))
    }

    @Test("a surrogate pair is never split")
    func surrogates() {
        let edit = NSourceEdit(from: "x 😀 y", to: "x 😃 y")
        #expect(edit?.insert == "😃")
        #expect(edit?.applied(to: "x 😀 y") == "x 😃 y")
    }

    @Test("front matter is apart from the body")
    func frontMatter() {
        let split = NRichLimits.split("---\ntitle: A\n---\n# Body\n")
        #expect(split.frontMatter == "---\ntitle: A\n---\n")
        #expect(split.body == "# Body\n")
        #expect(NRichLimits.split("# None\n").frontMatter.isEmpty)
    }

    @Test("reference links, footnotes and very long files are only shown")
    func limits() {
        #expect(NRichLimits.reason("See [a][b].\n\n[b]: https://a.dev\n") == NRichLimits.references)
        #expect(NRichLimits.reason("A claim.[^1]\n\n[^1]: The source.\n") != nil)
        #expect(NRichLimits.reason("```\n[b]: https://a.dev\n```\n") == nil)
        #expect(NRichLimits.reason("Words <kbd>K</kbd>\n") == nil)
        #expect(NRichLimits.reason(String(repeating: "a", count: 700_000)) == NRichLimits.tooLarge)
    }
}

/// ui/web's richEditor.test.ts on its messy files: nothing is written without an edit, and a typed letter changes only
/// itself.
@Suite("MarkdownEditor source")
struct MarkdownEditorSourceTests {
    static let messy = [
        "* one\n* two\n\n+ three\n+ four\n\n1) five\n2) six\n\nWords.\n",
        "Some __bold__ and _italic_ and ***both*** text.\n\nAnother *line* here.\n",
        "Title\n=====\n\nSub\n---\n\n## Closed ##\n\nBody text.\n",
        "| Name   | Count |\n|:-------|------:|\n| apples |     3 |\n| pears  |    12 |\n\nAfter the table.\n",
        "Before.\n\n~~~ts\nconst a = 1;\n~~~\n\nAfter the code.\n",
        "# Title\r\n\r\nFirst paragraph.\r\n\r\n- a\r\n- b\r\n",
        "Line one  \nline two\\\nline three\n\nNext paragraph.\n",
        "Intro text.\n\n<details>\n<summary>More</summary>\n\nHidden body.\n\n</details>\n\nOutro text.\n",
        "<p align=\"center\"><img src=\"logo.png\" width=\"80\"></p>\n\nA <kbd>Cmd</kbd> key.\n",
        "- [ ] todo\n- [x] done\n  - nested *item*\n\nText after the list.\n",
        "Grüße 😀 and 中文 text.\n\n> A quote with `code`.\n",
        "Just one paragraph without a newline",
        "First.\n\n\n\nSecond.\n",
        "# Heading\nWords right under it.\n",
    ]

    private func opened(_ text: String) -> (source: NRichSource, draft: NRichDraft) {
        (NRichSource(frontMatter: "", body: text), NRichDraft(NRichReader.read(text).document))
    }

    @Test("a file is what it was until it is edited", arguments: messy)
    func untouched(_ text: String) {
        var (source, draft) = opened(text)
        #expect(source.text == text)
        source.save(draft.document)
        #expect(source.text == text)
        _ = draft.applyRules(after: "x")
        source.save(draft.document)
        #expect(source.text == text)
    }

    @Test("a typed letter is all that changes", arguments: messy)
    func typed(_ text: String) {
        var (source, draft) = opened(text)
        let words = draft.document.blocks.firstIndex {
            $0.kind == .paragraph && $0.path.isEmpty && ($0.text.units.first?.isLetter ?? false)
        }
        guard let found = words else {
            Issue.record("no paragraph")
            return
        }
        draft.place(found, 0)
        draft.type("Q")
        source.save(draft.document)
        let edit = NSourceEdit(from: text, to: source.text)
        #expect(edit?.insert == "Q")
        #expect(edit.map { $0.to - $0.from } == 0)
    }

    @Test("a task's box changes only its mark")
    func task() {
        var (source, draft) = opened("Plan:\n\n- [ ] first\n- [ ] second\n")
        draft.toggleTask(draft.document.blocks[1].task?.item ?? 0)
        source.save(draft.document)
        #expect(source.text == "Plan:\n\n- [x] first\n- [ ] second\n")
    }

    @Test("a new block gets blank lines around it, and the file keeps its end")
    func blocks() {
        var (source, draft) = opened("One\n\nTwo")
        draft.place(0, 3)
        draft.breakBlock()
        draft.type("New")
        source.save(draft.document)
        #expect(source.text == "One\n\nNew\n\nTwo")
        draft.place(2, 3)
        draft.breakBlock()
        draft.type("End")
        source.save(draft.document)
        #expect(source.text == "One\n\nNew\n\nTwo\n\nEnd")
        draft.selection = draft.all
        draft.deleteSelection()
        source.save(draft.document)
        #expect(source.text.isEmpty)
    }

    @Test("line ends stay as the file has them")
    func lineEnds() {
        var (source, draft) = opened("One\r\n\r\nTwo\r\n")
        draft.place(1, 3)
        draft.breakBlock()
        draft.type("Three")
        source.save(draft.document)
        #expect(source.text == "One\r\n\r\nTwo\r\n\r\nThree\r\n")
    }
}

/// What the document is written as.
@Suite("MarkdownEditor writing")
struct MarkdownEditorWriterTests {
    private func rewritten(_ text: String) -> String {
        NRichWriter.write(NRichReader.tops(text))
    }

    @Test(
        "plain Markdown comes back as it was",
        arguments: [
            "# Title", "One **bold** and *italic* and ~~old~~ word.", "- a\n- b\n  - c\n- d", "1. a\n2. b",
            "- [x] a\n- [ ] b", "> a\n>\n> b", "```ts\nconst a = 1;\n```", "---", "| a | b |\n| --- | --: |\n| 1 | 2 |",
            "[words](https://a.dev \"Title\")", "https://a.dev/x", "A <kbd>K</kbd> key", "- a\n\n* b", "``a`b``",
        ])
    func same(_ text: String) {
        #expect(rewritten(text) == text)
    }

    @Test("other spellings get the usual one")
    func usual() {
        #expect(rewritten("Title\n===") == "# Title")
        #expect(rewritten("+ a\n+ b") == "- a\n- b")
        #expect(rewritten("__a__ _b_") == "**a** *b*")
        #expect(rewritten("    code") == "```\ncode\n```")
    }

    @Test("words that look like Markdown get backslashes, and only then")
    func escapes() {
        #expect(NRichInlineWriter.write(NRichText("a * b"), .paragraph) == "a * b")
        #expect(NRichInlineWriter.write(NRichText("# a"), .paragraph) == "\\# a")
        #expect(NRichInlineWriter.write(NRichText("1. a"), .paragraph) == "1\\. a")
        #expect(NRichInlineWriter.write(NRichText("*a*"), .paragraph) == "\\*a*")
        #expect(NRichInlineWriter.write(NRichText("a|b"), .cell) == "a\\|b")
        #expect(NRichInlineWriter.write(NRichText("bold ", style: NRichStyle(marks: .bold)), .paragraph) == "**bold**")
    }
}
