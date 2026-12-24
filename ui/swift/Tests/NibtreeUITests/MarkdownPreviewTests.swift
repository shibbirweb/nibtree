import CoreGraphics
import Testing

@testable import NibtreeUI

/// ui/web's links.test.ts: what opens in the browser, in the app, or not at all.
@Suite("MarkdownPreview links")
struct MarkdownPreviewLinkTests {
    private let context = NLinkContext(documentPath: "/repo/docs/guide.md", rootPath: "/repo") {
        $0.hasPrefix("/repo/")
    }

    @Test("web addresses open outside, and nothing else with a scheme opens")
    func addresses() {
        #expect(NMarkdownTargets.link("https://a.dev/x", context) == .external(url: "https://a.dev/x"))
        #expect(NMarkdownTargets.link("//a.dev", context) == .external(url: "https://a.dev"))
        #expect(NMarkdownTargets.link("mailto:me@a.dev", context) == .external(url: "mailto:me@a.dev"))
        #expect(NMarkdownTargets.link("javascript:alert(1)", context) == .blocked)
        #expect(NMarkdownTargets.link("file:///etc/hosts", context) == .blocked)
        #expect(NMarkdownTargets.link(" ", context) == .blocked)
    }

    @Test("a path is read from the document, or from the root with a slash")
    func paths() {
        #expect(
            NMarkdownTargets.link("../src/a%20b.ts?x=1#top", context)
                == .file(filePath: "/repo/src/a b.ts", anchor: "top"))
        #expect(NMarkdownTargets.link("/README.md", context) == .file(filePath: "/repo/README.md", anchor: nil))
        #expect(NMarkdownTargets.link("/repo/a.md", context) == .file(filePath: "/repo/a.md", anchor: nil))
        #expect(NMarkdownTargets.link("../../other/a.md", context) == .blocked)
        #expect(NMarkdownTargets.link("folder/", context) == .blocked)
        #expect(NMarkdownTargets.link("#set%20up", context) == .anchor(id: "set up"))
    }

    @Test("only images of the workspace load, and a remote one never does")
    func images() {
        #expect(NMarkdownTargets.image("a.PNG", context) == .local(filePath: "/repo/docs/a.PNG"))
        #expect(NMarkdownTargets.image("https://a.dev/a.png", context) == .remote(url: "https://a.dev/a.png"))
        #expect(NMarkdownTargets.image("data:image/png;base64,AA", context) == .data(url: "data:image/png;base64,AA"))
        #expect(NMarkdownTargets.image("data:text/html,x", context) == .blocked(reason: "Image not shown"))
        #expect(NMarkdownTargets.image("../../a.png", context) == .blocked(reason: "Image outside the workspace"))
        #expect(NMarkdownTargets.image("a.pdf", context) == .blocked(reason: "Unsupported image type"))
        #expect(NMarkdownTargets.image("#a", context) == .blocked(reason: "No image path"))
        #expect(!NMarkdownTargets.isPicture("/repo/.png"))
    }
}

/// ui/web's render.test.ts, slug.test.ts and scrollSync.test.ts.
@Suite("MarkdownPreview rendering")
@MainActor
struct MarkdownPreviewRenderTests {
    private func segments(_ lines: String...) -> [String] {
        NMarkdownSegments(lines.joined(separator: "\n")) { _, _ in nil }.segments
    }

    @Test("every block has its source line, and headings GitHub's ids")
    func lines() {
        #expect(
            segments("# Set *up* it!", "", "one", "", "- a") == [
                "<h1 id=\"user-content-set-up-it\" data-line=\"0\">Set <em>up</em> it!</h1>\n",
                "<p data-line=\"2\">one</p>\n", "<ul data-line=\"4\">\n<li data-line=\"4\">a</li>\n</ul>\n",
            ])
    }

    @Test("blocks between tags left open are one segment")
    func rawHTML() {
        #expect(segments("<div align=\"center\">", "", "# A", "", "</div>", "", "b").count == 2)
        #expect(NMarkdownSegments.balance("<div><br><img src=\"a\"/><!-- <p> --></div>") == 0)
        #expect(NMarkdownSegments.balance("<div><p>") == 2)
        #expect(NMarkdownSegments.balance("</div>") == -1)
    }

    @Test("a fence is highlighted, plain, or a diagram")
    func fences() {
        let html = NMarkdownSegments("```ts\na\n```") { code, language in "<b>\(language):\(code)</b>" }.segments
        let code = "<code class=\"language-ts\"><b>ts:a\n</b></code>"
        #expect(html == ["<pre class=\"md-code\" data-line=\"0\">\(code)</pre>\n"])
        #expect(segments("```", "<", "```") == ["<pre class=\"md-code\" data-line=\"0\"><code>&lt;\n</code></pre>\n"])
        #expect(segments("```mermaid", "graph", "```").first?.contains("md-mermaid-source") ?? false)
    }

    @Test("an image keeps its path, and styles are dropped")
    func cleans() {
        #expect(segments("![a](b.png)") == ["<p data-line=\"0\"><img data-gm-src=\"b.png\" alt=\"a\"></p>\n"])
        let nodes = NHTMLReader.read("<p style=\"color: red\" id=\"a\">b</p>", strict: true)
        let kept = NHTMLElement(tag: "p", attributes: ["id": "user-content-a"], children: [.text("b")])
        #expect(nodes == [.element(kept)])
    }

    @Test("a repeated heading gets a number")
    func slugs() {
        var slugs = NMarkdownSlugs()
        let ids = ["A b", "A b", "a-b-1", "Caf\u{E9} & co_1"].map { slugs.next($0) }
        #expect(ids == ["a-b", "a-b-1", "a-b-1-1", "caf\u{E9}--co_1"])
    }

    @Test("code becomes the web's spans, and keeps its result")
    func highlights() {
        let highlighter = NMarkdownHighlighter()
        var loads = 0
        let load = { (name: String) -> NCodeParser? in
            loads += 1
            return NCodeParser.known(name)
        }
        let html = highlighter.html("const a = 1;", language: "TypeScript", loadParser: load)
        #expect(html?.hasPrefix("<span class=\"tok-keyword\">const</span>") ?? false)
        #expect(highlighter.html("const a = 1;", language: "ts", loadParser: load) == html)
        #expect(highlighter.html("puts 1", language: "ruby", loadParser: load) == nil)
        #expect(highlighter.html("puts 2", language: "ruby", loadParser: load) == nil)
        #expect(loads == 2)
        #expect(highlighter.html("x", language: "unknown", loadParser: load) == nil)
        #expect(highlighter.turn(on: false))
        #expect(!highlighter.turn(on: false))
        #expect(highlighter.html("const a = 1;", language: "ts", loadParser: load) == nil)
    }

    @Test("a place between two blocks is in proportion, both ways")
    func lineMap() {
        let anchors = [(2, 100), (4, 200), (3, 210), (10, 500)].map { line, top in
            NMarkdownAnchor(line: line, top: CGFloat(top))
        }
        let map = NMarkdownLineMap(anchors: anchors, lineCount: 20, height: 1000)
        #expect(map.offset(line: 0) == 0)
        #expect(map.offset(line: 1) == 50)
        #expect(map.offset(line: 3) == 150)
        #expect(map.offset(line: 15) == 750)
        #expect(map.line(offset: 350) == 7)
        #expect(map.line(offset: 1000) == 20)
        let empty = NMarkdownLineMap(anchors: [], lineCount: 1, height: 0)
        #expect(empty.offset(line: 5) == 0)
    }
}

/// The page a preview builds, and what it waits for.
@Suite("MarkdownPreview page")
@MainActor
struct MarkdownPreviewPageTests {
    private func page(
        _ source: String, files: [String: NMarkdownMedia.Picture] = [:],
        diagrams: [String: NMarkdownMedia.Diagram] = [:]
    ) -> NMarkdownPage {
        let context = NLinkContext(documentPath: "/repo/a.md", rootPath: "/repo") { $0.hasPrefix("/repo/") }
        return NMarkdownPage(
            nodes: NMarkdownSegments(source) { _, _ in nil }.nodes,
            media: NMarkdownMedia(context: context, files: files, diagrams: diagrams))
    }

    @Test("the sheet knows where lines and ids are")
    func places() {
        let sheet = page("# One\n\ntext\n\n| a |\n| - |\n| b |").sheet(width: 500, turned: [])
        #expect(sheet.anchors.map(\.line) == [0, 2, 4, 4, 6])
        #expect(sheet.anchors.first?.top == 20)
        #expect(sheet.names["user-content-one"] == 20)
    }

    @Test("a local image waits, then shows why it could not be read")
    func images() {
        let waiting = page("![a](b.png)")
        #expect(waiting.files == ["/repo/b.png"])
        #expect(waiting.sheet(width: 500, turned: []).pending.map(\.media) == [.file("/repo/b.png")])
        let failed = page("![a](b.png)", files: ["/repo/b.png": .failed("Gone")])
        #expect(failed.sheet(width: 500, turned: []).pending.isEmpty)
        #expect(failed.parts(turned: []).map(\.text) == ["a: Gone"])
    }

    @Test("a diagram shows its source until it is drawn, or the reason it was not")
    func diagrams() {
        let source = "```mermaid\ngraph TD\n```"
        let waiting = page(source)
        #expect(waiting.diagrams == ["graph TD\n"])
        #expect(waiting.sheet(width: 500, turned: []).pending.map(\.media) == [.diagram("graph TD\n")])
        let failed = page(source, diagrams: ["graph TD\n": .failed("Bad")])
        #expect(failed.sheet(width: 500, turned: []).pending.isEmpty)
        #expect(failed.parts(turned: []).map(\.text) == ["Mermaid: Bad"])
    }

    @Test("a long note wraps inside the page")
    func notes() {
        let face = NMarkdownView.Variant.document.pageFace
        let note = NMarkdownNote("A chart of every visit: Remote image not loaded", face: face)
        let whole = note.size(room: nil)
        let narrow = note.size(room: 150)
        #expect(narrow.width == 150)
        #expect(narrow.height > whole.height)
        #expect(note.baseline(room: 150) > note.baseline(room: nil))
    }
}

/// ui/web's previewScrollSync.ts: one side leads, and the other's own scrolling does not come back.
@Suite("MarkdownPreview scroll sync")
@MainActor
struct MarkdownPreviewSyncTests {
    private final class Editor: NMarkdownSourceView {
        var topLine = 0.0
        var isAtEnd = false
        var onscroll: (@MainActor () -> Void)?
        var asked: [Double] = []

        func scroll(toLine line: Double) { asked.append(line) }
        func scrollToEnd() { asked.append(-1) }
    }

    private final class Page: NMarkdownScrolledPage {
        var topLine = 0.0
        var isAtEnd = false
        var asked: [Double] = []

        func show(line: Double) { asked.append(line) }
        func showEnd() { asked.append(-1) }
    }

    @Test("the page follows the editor, which then hears nothing of it")
    func followsEditor() {
        let (sync, editor, page) = (NMarkdownScrollSync(), Editor(), Page())
        sync.page = page
        sync.listen(to: editor)
        editor.topLine = 12.5
        editor.onscroll?()
        #expect(page.asked == [12.5])
        sync.previewScrolled()
        #expect(editor.asked.isEmpty)
        editor.isAtEnd = true
        editor.onscroll?()
        #expect(page.asked == [12.5, -1])
    }

    @Test("the editor follows the page")
    func followsPage() {
        let (sync, editor, page) = (NMarkdownScrollSync(), Editor(), Page())
        sync.page = page
        sync.listen(to: editor)
        page.topLine = 3
        sync.previewScrolled()
        #expect(editor.asked == [3])
        #expect(sync.previewLeads)
        editor.onscroll?()
        #expect(page.asked.isEmpty)
        sync.listen(to: nil)
        #expect(editor.onscroll == nil)
    }

    @Test("the lead ends after a moment")
    func leadEnds() {
        let sync = NMarkdownScrollSync()
        let now = ContinuousClock.Instant.now
        #expect(sync.lead(.editor, now: now))
        #expect(!sync.lead(.preview, now: now + .milliseconds(100)))
        #expect(sync.lead(.preview, now: now + .milliseconds(200)))
    }
}
