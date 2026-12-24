# Part 51 results: DiffFrame

- Done: `NDiffFrame`, the Swift twin of the web `DiffFrame`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web, except `onready` (below). Also its story, 13 parity
  scenarios in two files, `DiffFrameTests` (10 tests), the harness case and a web adapter that puts a scenario's slots
  where CodeMirror's MergeView and find panels go.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The web's `onready` hands over elements. Here the editors are the `original` and `modified` content and the find
    bars `findOriginal` and `findModified`, as in `NMergeStackFrame`. `overview` is new: what the app draws in the
    `ruler` room, which on the web it adds to the body itself.
  - Inline shows `modified` and `findModified` alone. `modified` keeps its state when the layout changes.
  - A find bar's row is there only while its slot draws a view, like the web's `:has(.cm-panels)`.
  - `sideLabels` is an `NDiffSideLabels`, for `NDiffView` too. Without a `ratio` binding the frame keeps its own.
  - One canvas draws the background, labels and lines; a second one, only with a find slot, covers it behind the bars.
    The handle and the tooltips are made once the pointer enters.
  - `oncontextmenu` gets the `NSEvent` of a right click or Ctrl click in the panes, in place of an editor's own menu.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NDiffFrame.swift`, `Layout/NDiffFrameLook.swift`,
    `Layout/NDiffFramePlacement.swift`, `Logic/NDiffFramePlan.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesDiffFrame.swift`, `Parity/Groups/EditorDiffFrame.swift` and
    `Parity/Groups/EditorNodeView.swift` (new; the `view` half of `EditorNode.swift`, which was near the line limit);
    `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/DiffFrame.json`, `ui/swift/parity/DiffFrame.states.json`,
    `ui/swift/Tests/NibtreeUITests/DiffFrameTests.swift`, `ui/web/src/native/adapters/DiffFrame.svelte` (new).
- Open questions:
  - A likely web bug, copied here so the pictures match, read from the CSS and not seen in a browser: inline, the label
    and the find bar are only `1 - ratio` of the width (half by default), as `:last-child` gives them
    `flex-grow: var(--diff-right)` with nothing beside them. DiffFrame.svelte's own comment says "over the whole
    width". To fix both, give inline a `flex-grow` of 1 on the web and drop `(1 - ratio)` in `NDiffFramePlan.labels`
    and `findBars`.
  - The web's labels sit up to 24 points off the panes' line when `ratio` is not 0.5, as their padding is shared out
    first. Copied too.
- For part 52: with one line between the sides, the frame draws it down the whole body. On the web it is the second
  editor's border, so it may end with the text. `aligned` panes scroll as one on the web; here each pane scrolls
  itself, so `NDiffView` has to keep them in step.
- For part 58, look first at:
  - Compile errors in `NDiffFrame` (five content types with defaults) and `EditorDiffFrame`.
  - `diff-frame-connected` and `diff-frame-ratio`: lines and the connector at fractions of a point.
  - `diff-frame-find`: the row's lines, and that the canvas behind the bars covers the frame's line.
  - `diff-frame-long-inline`: both names cut in proportion, with the arrow between them.
  - By hand in the story: drag the line, open Find, change the layout, right-click a pane, and rest on a label.
- CI: see the pull request; only the two frontend jobs run.
- PR: #265 (draft, into `feat/GM-146-swift-ui-library`).
