# Part 52 results: DiffView

- Done: `NDiffView`, the Swift twin of the web `DiffView`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web. Also its story, 12 parity scenarios in three files,
  `TextDiffTests` and `DiffViewTests` (18 tests), the harness case and a web adapter that takes the texts as lists of
  lines and waits for the language.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The diff is a port of `@codemirror/merge` 6.12.2 (`NTextDiff`, `NDiffMatch`, `NDiffTidy`, `NDiffChunk`), its slips
    included, so both apps mark the same words. `NMergeView` can use it.
  - One canvas draws each pane at rest. Both panes become `NSTextView`s on TextKit 1 once the pointer is over the diff,
    a text does not fit or it has `extensions`. They scroll up and down together (`NDiffScroll`), by the new side's bar.
  - `ImageRenderer` cannot draw an AppKit view, so every scenario has text that fits.
  - `extensions` are `NCodeEditorExtension`, as in `NCodeEditor`. Each pane's text view is handed over; inline, its
    text has the removed lines too. The app's line numbers are not character places there.
  - The library's own look is copied as it is: side by side, a changed line is always the "modified" blue, also when it
    is new, while its number has the kind's color. The app's `cm-diffAdded` classes are not part of the library.
  - CodeMirror has two reds of its own inline that are no tokens: `#ee4433` for the bar beside removed lines and
    `#ff000033` behind removed words. `danger` and `diffRemovedWord` stand in: within the check's tolerance by
    calculation, except the bar in dark, which is 2 points wide.
  - `NDiffFrame` got an internal `divided(to:)`: here the line between the sides ends with the text, as on the web.
- Files:
  - New in `ui/swift/Sources/NibtreeUI`: `Components/NDiffView.swift`; `Logic/NTextDiff.swift`, `NDiffMatch.swift`,
    `NDiffTidy.swift`, `NDiffChunks.swift` and `NDiffRows.swift`; `Layout/NDiffPane.swift`, `NDiffPaneLook.swift`,
    `NDiffPanePaint.swift`, `NDiffPaneLayout.swift`, `NDiffPaneText.swift` and `NDiffPaneView.swift`.
  - Changed there: `Components/NDiffFrame.swift`, `Layout/NDiffFrameLook.swift`, and `Layout/NCodePage.swift` and
    `NCodeEditorText.swift` (one `private` less in each).
  - `ui/swift/Sources/NibtreeShowcase`: `StoriesDiffView.swift` and `Parity/Groups/EditorDiffView.swift` (new);
    `StoriesNavigation.swift`, `Parity/Groups/EditorNode.swift` and `EditorNodeView.swift` (changed).
  - `ui/swift/parity/DiffView.json`, `DiffView.long.json` and `DiffView.states.json`, the two test files, and
    `ui/web/src/native/adapters/DiffView.svelte` (new).
- Differences from the web that no scenario shows:
  - A drag over a live pane also selects removed lines (inline), and colors the filler above a selected line.
  - The diff is worked out on the main thread, as on the web, and kept for the next time.
- Open questions: none for the plan. `EditorNode.swift` has 255 lines, so `NMergeView` may need to split it.
- For part 58, look first at:
  - Compile errors in `NTextDiff` (the two searches joined with `??`), `NDiffPaneView` and `NDiffPaneSetter`.
  - `TextDiffTests.random`, which checks the port on 60 random texts, then `DiffViewTests.balanced`.
  - `diff-view-aligned` and `diff-view-long-aligned`: the filler's stripes, drawn as lines where WebKit has a gradient.
  - `diff-view-inline`: the height of the box behind new and removed words, from the font's rounded sizes.
  - `diff-view-ratio`: columns at fractions of a point.
  - The `DiffFrame` scenarios must not move.
  - By hand in the story: the words must not move when the pointer enters; with "Long file", both sides scroll as one,
    also over the numbers; select and copy; change the layout while scrolled; drag the line.
- CI: see the pull request; only the two frontend jobs run.
- PR: PRNUM (draft, into `feat/GM-146-swift-ui-library`).
