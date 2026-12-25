# Part 47 results: MarkdownPreview

- Done: `NMarkdownPreview`, the Swift twin of the web `MarkdownPreview`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props as the web, all required ones required; the exported `scrollToLine` and `topLine` are
  `.control(NMarkdownPreviewControl)`. Also its story, 11 parity scenarios, `MarkdownPreviewTests` (17 tests), the
  harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - It is an `NRichEditorHost` with an `NMarkdownView` page in it. The model renders in the first body, so there is no
    "Loading preview..." line; later edits wait 150 ms to 1 s, by the time of the last render, as on the web.
  - `loadParser` returns an `NCodeParser` at once: the library's grammars are built in. `NCodeParser.known` has ts, js,
    html, md and css; any other language is plain until the library colors it.
  - `view` is a new protocol, `NMarkdownSourceView` (`topLine`, `isAtEnd`, `onscroll`, `scroll(toLine:)`,
    `scrollToEnd()`), in place of CodeMirror's `EditorView`.
  - Nothing in macOS draws mermaid. The app sets a drawer once with `NMarkdownDiagrams.configure`, which returns SVG;
    without it a diagram shows its source.
  - `loadImage` returns a `data:` or a `file:` URL. An image is asked for within a screen of what is in view.
  - A render lays out the whole page again. The web replaces only the blocks that changed.
  - The parity page waits for `[data-waiting]` now, both for the picture and for the time, since the web's engine loads
    on first use. Only this adapter sets it.
- Files:
  - In `ui/swift/Sources/NibtreeUI/Logic` (new): `NMarkdownTargets`, `NMarkdownSegments`, `NMarkdownHighlighter`,
    `NMarkdownLineMap`, `NMarkdownScrollSync` and `NMarkdownDiagrams`; `NMarkdownDocument` and `NHTMLReader` (changed).
  - In `ui/swift/Sources/NibtreeUI/Layout` (new): `NMarkdownPreviewModel`, `NMarkdownMediaLoader`,
    `NMarkdownBuilderPreview`, `NMarkdownNote` and `NDashedBorder` (taken out of `NEmptyState`).
  - Changed in `Layout`: `NMarkdownBox`, `NMarkdownBuilder`, `NMarkdownBuilderBlocks`, `NMarkdownBuilderLists`,
    `NMarkdownFace`, `NMarkdownFlow`, `NMarkdownFrame`, `NMarkdownGrid`, `NMarkdownInk`, `NMarkdownObject`,
    `NMarkdownPage`, `NMarkdownSheet` and `NRichEditorHostWatch`.
  - In `ui/swift/Sources/NibtreeUI/Components`: `NMarkdownPreview.swift` (new); `NMarkdownView.swift`,
    `NRichEditorHost.swift` (`scroll(to:smooth:)`) and `NEmptyState.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMarkdownPreview.swift` and
    `Parity/Groups/EditorMarkdownPreview.swift` (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift`
    (changed).
  - `ui/swift/parity/MarkdownPreview.json`, `ui/swift/Tests/NibtreeUITests/MarkdownPreviewTests.swift`,
    `ui/web/src/native/adapters/MarkdownPreview.svelte` and `ui/web/src/native/waiting.ts` (new);
    `ui/web/src/native/main.ts` and `ui/web/src/native/NativePage.svelte` (changed).
- Open questions:
  - Likely a web bug, copied here: the preview's sanitizer drops `style`, and markdown-it writes a table column's
    alignment as one, so `:--`, `:-:` and `--:` do nothing in the preview. They work in MarkdownView.
- Differences from the web that no scenario shows:
  - An image that is still loading is an empty box; the web's may show its `alt` in it. No link has a tooltip.
  - A diagram being drawn is not dimmed, one far from view is not let go, and a change of color theme draws diagrams
    again only when light or dark changes.
  - A new render drops the selection, and opens or closes folds only when their number changes.
- For part 58, look first at:
  - Compile errors in the new files above, then `NMarkdownBuilder` and `NMarkdownFlow`, which `NMarkdownView` shares:
    its scenarios must not move. The same for `empty-state` scenarios with a dashed box.
  - `markdown-preview-images` and `markdown-preview-long-note`: the dashed box, its dashes and its baseline.
  - `markdown-preview-code`: the `tok-*` colors and the height of a code line.
  - `markdown-preview-aligned-table` and `markdown-preview-raw-html`: what the sanitizer drops.
  - Speed: the host always has its AppKit probe here (`onscroll` and `control` are set), even when nothing scrolls. If
    the preview is slow, leave the probe out of a page that does not scroll.
  - By hand in the story: scroll each side, type, click a task box, "the end" and "Line 10".
- For part 48: `NCodeParser`, `NMarkdownTargets`, `NMarkdownDiagrams`, `NMarkdownNote` and `NMarkdownMediaLoader` are
  what the web's rich node views use too.
- For part 50: `NCodeEditor`'s controller should be an `NMarkdownSourceView`.
- CI: see the pull request; only the two frontend jobs run.
- PR: #261 (draft, into `feat/GM-146-swift-ui-library`).
