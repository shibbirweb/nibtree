# Part 46 results: MarkdownView

- Done: `NMarkdownView`, the Swift twin of the web `MarkdownView`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `source`, `label`, `render`, `variant`, `onToggle` and
  `onLink`. Also its story, 12 parity scenarios, `MarkdownParserTests` (12 tests), `MarkdownViewTests` (13 tests),
  the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The parser is a port of markdown-it 15 with the web's options (`html`, `linkify`) and `markdownTasks`, in plain
    Swift. It writes the same HTML, which `NHTMLReader` reads and cleans, so `render` returns HTML as on the web.
  - One canvas draws a page. A page over 4000 points is a lazy column of 2000 point canvases. The pointer adds a layer
    for links, task boxes and selecting (drag, double click, Cmd+A, Cmd+C), and the canvas draws the selection, so
    words never move. A code block or a table wider than the page gets a scroll view of its own.
  - Pages are shared by their HTML, with their last 4 widths.
  - `NTypography` knows weight 900 now: CSS `bolder` in a heading.
- Files:
  - In `ui/swift/Sources/NibtreeUI/Logic` (new): `NMarkdownToken`, `NMarkdownLinks`, `NMarkdownEntity`,
    `NMarkdownBlocks`, `NMarkdownBlockRules`, `NMarkdownLists`, `NMarkdownTables`, `NMarkdownInline`,
    `NMarkdownInlineLinks`, `NMarkdownEmphasis`, `NMarkdownDocument` and `NHTMLReader`.
  - In `ui/swift/Sources/NibtreeUI/Layout` (new): `NMarkdownFace`, `NMarkdownBox`, `NMarkdownBuilder`,
    `NMarkdownBuilderBlocks`, `NMarkdownBuilderLists`, `NMarkdownLines`, `NMarkdownObject`, `NMarkdownSheet`,
    `NMarkdownFlow`, `NMarkdownGrid`, `NMarkdownInk`, `NMarkdownPage`, `NMarkdownFrame` and `NMarkdownTouch`.
  - `Components/NMarkdownView.swift` (new); `Layout/NBulletListLook.swift` and `Theme/NTypography.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMarkdownView.swift` and `Parity/Groups/EditorMarkdownView.swift`
    (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/MarkdownView.json`, `ui/swift/parity/MarkdownView.blocks.json`, the two test files and
    `ui/web/src/native/adapters/MarkdownView.svelte` (new).
- Open questions:
  - Likely a web bug, copied here: in `markdown.css` the rule `:is(p, ul, ..., .md-mermaid)` weighs as much as a
    class, so it wins over `li > ul`, `li > p` and `hr`. A nested list has 16 points under it, not 0. A fix belongs in
    both twins (`markdown.css`, `NMarkdownBuilder`), as its own change.
- Differences from the web that no scenario shows:
  - Images come from `data:` and `file:` only. Another one shows its `alt`; the web shows a broken image.
  - Inline SVG in the HTML is dropped, `mark` has no color, `colspan` counts as one cell, and about 200 named
    characters are known, not all.
  - Bare links and mail addresses follow shorter patterns than linkify-it's.
  - A selection inside a block that scrolls stays in that block, and the web's scroll bar takes room below it.
  - In a flex column the web's document is only as wide as its text (its auto margins); Swift fills the width.
- For part 58, look first at:
  - Compile errors in `Logic/NMarkdown*.swift` and `Layout/NMarkdown*.swift`: about 4500 new lines.
  - `markdown-view-code`: the height of a code line, from the browser's `monospace` (taken as Menlo) and the code font.
  - `markdown-view-tasks`: the box's place and its check on the theme's accent.
  - `markdown-view-table` and `markdown-view-table-wraps`: column widths, and where the 1 point lines fall.
  - `markdown-view-lists`: the circle, the square and the numbers' digits.
  - By hand in the story: click a task, the link and "More"; select over several blocks and copy; scroll the code.
- For parts 47 to 49: `render` takes an engine's HTML, and `md-block` wrappers are read as in `markdown.css`. The
  `md-mermaid` and `tok-*` classes and the image placeholder have no style yet.
- CI: see the pull request; only the two frontend jobs run.
- PR: #259 (draft, into `feat/GM-146-swift-ui-library`).
