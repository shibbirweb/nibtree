# Part 54 results: MergeFrame

- Done: `NMergeFrame`, the Swift twin of the web `MergeFrame`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web, except `onready` (below). Also its story, 11 parity
  scenarios in two files, `MergeFrameTests` (9 tests), the harness case and a web adapter that puts a scenario's slots
  in the panes.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The web's `onready` hands over elements. Here the editors are the `left`, `result` and `right` content, as in
    `NMergeStackFrame` and `NDiffFrame`. Ribbons are measured from the panes' top, which is under the titles.
  - `labels` is the `NMergeLabels` that `NMergeStackFrame` has. `colors` and `applyTitles` are the new `NMergeSides`,
    one value per connector.
  - `NThreeSplit` is the port of `logic/threeSplit.ts` (`read`, `moved`, `even`), public for `NMergeView` and the app.
    Without a `split` binding the frame keeps its own.
  - One canvas draws the titles, the backgrounds and the lines at the result's sides. The handles and the tooltips of
    the left and right titles are made once the pointer enters.
  - A result title that does not fit is cut in its dim file name, but the dots have the title's own color, as CSS says.
  - Copied from the web: when only one connector has buttons, the other is narrow, but both gaps between the titles
    stay wide, so titles and panes do not line up there.
- Files:
  - New in `ui/swift/Sources/NibtreeUI`: `Components/NMergeFrame.swift`, `Layout/NMergeFrameLook.swift`,
    `Layout/NMergeFramePlacement.swift`, `Logic/NMergeFramePlan.swift`, `Logic/NThreeSplit.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMergeFrame.swift` and `Parity/Groups/EditorMergeFrame.swift` (new);
    `StoriesNavigation.swift`, `Parity/Groups/EditorNode.swift` and `EditorNodeView.swift` (changed).
  - `ui/swift/parity/MergeFrame.json`, `ui/swift/parity/MergeFrame.states.json`,
    `ui/swift/Tests/NibtreeUITests/MergeFrameTests.swift`, `ui/web/src/native/adapters/MergeFrame.svelte` (new).
- Open questions:
  - A web bug, read from the code and not tried in a browser: `SplitHandle.svelte` ignores its `resetRatio`, its
    double-click always sets 0.5. So a double-click in the web `MergeFrame` does not make even thirds, though both docs
    say it does. The Swift handle does use `resetRatio`. The web fix is `ratio = resetRatio` in `ondblclick`; not made
    here, as this part is the Swift twin only.
- For part 55: `EditorNode.swift` has 273 lines, so `NMergeView`'s case has to stay under 27 or the file needs a split.
- For part 58, look first at:
  - Compile errors in `NMergeFrame` (three content types, `NMergeSides`) and in `NMergeFrameLook.draw` (its closures).
  - `merge-frame-long-text` and `merge-frame-long-result`: where the titles are cut, and the dots' color.
  - `merge-frame-one-side` and `merge-frame-right-side`: a wide and a narrow connector, and three columns at fractions
    of a point in `merge-frame-split`.
  - By hand in the story: drag both edges to their limits, double-click them, press a chunk's button, turn Buttons off,
    and rest on the left title.
- CI: see the pull request; only the two frontend jobs run.
- PR: #267 (draft, into `feat/GM-146-swift-ui-library`).
