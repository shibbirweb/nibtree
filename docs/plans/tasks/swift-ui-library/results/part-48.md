# Part 48 results: MarkdownEditor

- Done: `NMarkdownEditor`, the Swift twin of the web `MarkdownEditor`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props as the web, all required ones required; the exported `format`, `toggleLink`, `focus`
  and `flush` are `.control(NMarkdownEditorControl)`. Also its story, 14 parity scenarios, `MarkdownEditorTests` and
  `MarkdownEditorDraftTests` (28 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - No `NSTextView`: it cannot draw the preview's tables, lists and chips to 99%. The document is a flat list of blocks
    (`NRichDocument`), each with the containers it is in. `NRichBoxes` turns it into an `NMarkdownPage`, so the canvas
    of `NMarkdownView` draws it, and `NRichSurface` over it takes the pointer, the keyboard and input methods.
  - The page is the `content` of `NRichEditorHost`, not an `onready` view as part 49 advised: it shares the drawing.
    When the page starts to scroll, its new surface takes the keyboard back.
  - Saving (`NRichSource`) keeps the text of every block that did not change. A changed block's edit is fitted into its
    own spelling, read back, and used only when it is the same document; else that block is written anew.
  - HTML never makes a file read-only here: each piece stays in the document as written. Reference links, footnotes and
    over 600 KB do, with the web's words.
  - `getSource` is read in the first body, so there is no "Loading editor..." line and no loading error.
  - Code and tables wider than the page stay on the one canvas, and the surface scrolls them.
- Files:
  - In `ui/swift/Sources/NibtreeUI/Logic` (new): `NSourceEdit` (with `NRichLimits`), `NRichText`, `NRichDocument`,
    `NRichReader`, `NRichWriter`, `NRichInlineWriter`, `NRichSource`, `NRichDraft`, `NRichDraftJoins`,
    `NRichDraftLists`, `NRichDraftStyles` (with `NRichAction`) and `NRichDraftRules`.
  - In `ui/swift/Sources/NibtreeUI/Layout` (new): `NMarkdownEditorLook`, `NMarkdownFlowMarks` (out of
    `NMarkdownFlow`), `NRichBoxes`, `NRichBoxesWords`, `NRichGeometry`, `NRichMoves`, `NRichEditorModel`,
    `NRichEditorModelPage`, `NRichSurface`, `NRichSurfaceInput` and `NRichSurfaceKeys`.
  - Changed in `Layout`: `NMarkdownBox`, `NMarkdownBuilderBlocks`, `NMarkdownFlow`, `NMarkdownGrid`, `NMarkdownInk`,
    `NMarkdownLines` (keeps its last rows), `NMarkdownObject`, `NMarkdownPage` and `NMarkdownSheet`.
  - `Components/NMarkdownEditor.swift` (new).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMarkdownEditor.swift` and
    `Parity/Groups/EditorMarkdownEditor.swift` (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift`
    (changed).
  - `ui/swift/parity/MarkdownEditor.json`, the two test files and `ui/web/src/native/adapters/MarkdownEditor.svelte`
    (new).
- Differences from the web that no scenario shows:
  - A line break in the source's own paragraph is taken to show as a line break, from `white-space: pre-wrap`.
  - An empty paragraph is not written; the web writes `&nbsp;`. A task without words reads back as plain text.
  - Return in a table's cell goes to the cell under it, since Markdown has no second line there.
  - An image that is not shown has no words in its box and no tooltip. A tab in code is as wide as CoreText's.
  - No spelling check, no drag of selected text, and Copy has no HTML, only plain text and Markdown.
  - A click under the words puts the caret at the end. On the web that works in 60% of the window's height.
  - The scenarios are at least 580 points high for that height, so the web's page does not scroll.
- Open questions: none for the plan.
- For part 58, look first at:
  - Compile errors in the new files (about 4300 lines), first `NRichSurfaceInput`: `NSTextInputClient` has no main actor
    in the macOS 26 SDK, so it is `@preconcurrency`, which would warn in an SDK that has it.
  - `MarkdownView` and `MarkdownPreview` scenarios must not move: they share the changed `Layout` files.
  - `markdown-editor-tasks`: the box's place, and the line through done words.
  - `markdown-editor-code`: the language at the right of the last line.
  - `markdown-editor-table`: every second row is shaded counting the titles, since the web has one `tbody`.
  - `markdown-editor-image`: the web may add a separator image of its own after an image.
  - By hand in the story: type in each kind of block, Return, Backspace, Tab, undo, an accent by holding a key, select
    over blocks, type until the page scrolls, and scroll the long code sideways.
- For part 50: `NRichSurface` and `NRichGeometry` show one way to take text input over a canvas.
- CI: see the pull request; only the two frontend jobs run.
- PR: #262 (draft, into `feat/GM-146-swift-ui-library`).
