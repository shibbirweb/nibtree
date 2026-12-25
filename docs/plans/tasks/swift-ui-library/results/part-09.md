# Part 9 results: CodeView

- Done: `NCodeView`, the Swift twin of the web `CodeView`, written but **not compiled**: no Swift job runs before
  part 58 (D13). One canvas draws the box, the line numbers and the code at rest. It becomes selectable text once the
  pointer is over it, and a scroll view once the code does not fit, where the line numbers stay at the left. Also its
  story, eight parity scenarios, `CodeViewTests` (6 tests), `CodeHighlightTests` (10 tests) and the harness case. A
  web adapter, `ui/web/src/native/adapters/CodeView.svelte`, lets a scenario give `source` as a list of lines, since
  code in one JSON string breaks the 120-column rule.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - Swift has no CodeMirror, so the colors come from a small highlighter of our own, `NCodeHighlight`, in plain Swift
    with no view code. It follows Lezer's grammars and `classHighlighter` for ts, js, html, svelte (read as HTML, as
    on the web), the CSS inside pages, and CommonMark. Parts that show code later (CodeEditor, DiffView, MergeView)
    can use it.
  - It never fails: what it does not understand stays plain, and each bracket ends at its closer.
  - Colored sources are shared by every view that shows them (`NCodePage.shared`, emptied past 2 million characters).
    A line's Core Text line is made when it is first drawn.
  - Code past 200 lines is drawn and selected 200 lines at a time, only the chunks in sight, since one canvas of a
    long file is taller than a layer can be. The Copy button copies all of it.
  - Tabs are drawn as 4 spaces, CodeMirror's `tab-size`. The Copy button copies the source as it is; copying a
    selection gives the spaces.
- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NCodeView.swift`;
  `Sources/NibtreeUI/Layout/NCodeViewLook.swift` (sizes, drawing), `NCodeViewLayout.swift` (layout, pages, Copy
  button), `NCodePage.swift` (lines, fonts, colors); `Sources/NibtreeUI/Logic/NCodeSheet.swift`,
  `NCodeScript*.swift` (6 files), `NCodeMarkup.swift`, `NCodeStyles.swift`, `NCodeMarkdown*.swift` (2 files) and
  `NCodeLines.swift` (its `editor` function); `Sources/NibtreeShowcase/Parity/Groups/EditorNode.swift`,
  `Sources/NibtreeShowcase/StoriesNavigation.swift`, `parity/CodeView.json`,
  `Tests/NibtreeUITests/CodeViewTests.swift`, `Tests/NibtreeUITests/CodeHighlightTests.swift`.
- Open questions:
  - The colors were written from the grammars and never compared with the web's output. Known gaps: JSX, `using`
    declarations, Markdown emphasis that crosses quote marks, and SGML-like oddities in HTML.
  - No scenario shows code that scrolls: `ImageRenderer` cannot draw a scroll view. `code-view-heights` sets every
    height with code that fits; the tests cover when it scrolls.
  - The font is without ligatures, the web's default. Settings' ligature switch has no way in yet.
  - The web's code font size, weight and family follow Settings; here they are the tokens'.
- For part 58, look first at:
  - Compile errors in `Logic/NCodeScript*.swift`: it is the most new code.
  - `code-view-ts`, `code-view-js` and `code-view-markup`: a wrong color shows as a whole word that differs. Links in
    `code-view-markdown`: the underline's height, and the gaps WebKit leaves around descenders.
  - `CodeHighlightTests.edges`, which runs unfinished code through every language.
  - By hand: the words must not move when the pointer enters a block; the line numbers must stay in place when long
    lines scroll sideways; a 4000-line file must scroll smoothly.
- PR: #222 (draft, into `feat/GM-146-swift-ui-library`).
