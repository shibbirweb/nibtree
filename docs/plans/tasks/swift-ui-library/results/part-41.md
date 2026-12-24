# Part 41 results: CommitGraph

- Done: `NCommitGraph`, the Swift twin of the web `CommitGraph`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `row`, `laneCount`, `rowHeight`, `head`, `merge` and
  `nodeOnly`. One canvas draws the lines, the halo and the node. Also its story, 7 parity scenarios,
  `CommitGraphTests` (6 tests) and the harness case. No web adapter: JSON holds every prop.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The web's `GraphRowData` is `NGraphRow`, with the edge kinds `pass`, `into` and `out` (0, 1 and 2, as on the
    web; `in` is a Swift keyword).
  - The web's `graphWidth` is `NCommitGraph.width(laneCount:)`, for `NDataTable`'s `leadWidth`.
  - A merge's ring is filled with `nibtreeRowBackground` (the web's `--row-bg`), which `NDataTable` sets.
  - Lane colors come from the generated `GMPalette.graphLane`, the same in every theme, as on the web.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NCommitGraph.swift`, `Layout/NCommitGraphLook.swift`,
    `Logic/NGraphModel.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesCommitGraph.swift` and `Parity/Groups/EditorCommitGraph.swift`
    (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/CommitGraph.json`, `ui/swift/Tests/NibtreeUITests/CommitGraphTests.swift` (new).
- Open questions: the DataTable story and scenarios still use a commit icon as their lead (part 22 had no twin to
  use). `commit-graph-in-table` covers the pair, so they were left alone.
- For part 58, look first at:
  - `commit-graph-many-lanes`: curves across many lanes, and lanes past the 24th cut off at the right edge.
  - `commit-graph-in-table`: the selected row's ring is filled with the selection color, not the panel's.
  - Speed of `commit-graph-empty`: two tiny canvases against two tiny SVGs.
  - By hand in the story: hover and select the merge row, and switch to "Only the nodes".
- CI: see the pull request; only the two frontend jobs run.
- PR: #254 (draft, into `feat/GM-146-swift-ui-library`).
