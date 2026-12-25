# Part 55 results: MergeView

- Done: `NMergeView`, the Swift twin of the web `MergeView`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web. Also its story, 9 parity scenarios in two files,
  `MergeViewTests` (10 tests), the harness case and a web adapter that takes the texts as lists of lines and waits for
  the language and the ribbons.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `NMergeChunk` has a `Range<Int>` for each pane, where the web has a `[start, end)` pair.
  - One canvas draws each pane at rest. All three become text views (`NCodeEditorText` on TextKit 1) once the pointer
    is over the merge, the result gets the keyboard, a text does not fit or there are `extensions`.
  - `ImageRenderer` cannot draw an AppKit view, so every scenario has text that fits.
  - The panes scroll as one by `NMergeScroll`; a shorter one stops at its end. It also tells the ribbons where the
    panes are, on the next turn of the main queue, as the web measures in the next frame.
  - The resting pane fills its own background, so the frame's lines at the result's sides are hidden, as on the web,
    where the editors cover them.
  - The buttons' column is 36 points wide, and 40 when a chunk shows two buttons. A gap has no buttons and no color.
  - `extensions` go to all three panes, as the web's code does. The web doc says "the result pane" only.
- Files (under `ui/swift`):
  - New in `Sources/NibtreeUI`: `Components/NMergeView.swift`; `Logic/NMergeChunks.swift`;
    `Layout/NMergeViewLook.swift`, `NMergeViewRest.swift`, `NMergePaneView.swift` and `NMergeGutterView.swift`.
  - Changed there: `Layout/NCodeEditorText.swift` and `NCodeEditorPlaces.swift` (`onbackground`, `marksActiveLine`).
  - `Sources/NibtreeShowcase`: `StoriesMergeView.swift` and `Parity/Groups/EditorMergeView.swift` (new);
    `StoriesNavigation.swift`, `Parity/Groups/EditorNode.swift`, `EditorNodeView.swift` and `EditorNodeLines.swift`
    (changed).
  - `parity/MergeView.json`, `parity/MergeView.states.json`, `Tests/NibtreeUITests/MergeViewTests.swift`, and
    `ui/web/src/native/adapters/MergeView.svelte` (new).
- Differences from the web that no scenario shows:
  - A `left`, `result` or `right` set from outside is shown, as one step to undo in the result. The web's editors keep
    the text they started with (read from the code, not tried in a browser).
  - The result has the editor's keys and undo; the web's has no keymap and no history.
  - The left pane has no vertical scroll bar: it would stand between the text and its numbers.
- Open questions: the web `MergeView` not showing a new `result` looks like a bug, since its doc says the app applies
  the chunks. Not changed here, as this part is the Swift twin only.
- `EditorNode.swift` has 283 lines, so part 56 or 57 has to split it.
- For part 58, look first at:
  - Compile errors in `NMergePaneView`, `NMergeGutterView` (an `NSButton` subclass) and `NMergeView.props`.
  - The `CodeEditor` tests and the editor's active line: `NCodeEditorText` changed.
  - `merge-view-long`: its longest lines fit with about 3 points to spare. If the pane goes live there, the picture
    is wrong: make the scenario wider.
  - `merge-view-kinds`: the left pane's numbers at its right edge, and the buttons' place on their rows.
  - `merge-view-end`: a ribbon to a gap after the last line.
  - By hand in the story: the words must not move when the pointer enters; apply and ignore each chunk, then undo;
    type in the result; with "Long file", scroll each pane, also over the numbers, and watch the ribbons.
- CI: see the pull request; only the two frontend jobs run.
- PR: #268 (draft, into `feat/GM-146-swift-ui-library`).
