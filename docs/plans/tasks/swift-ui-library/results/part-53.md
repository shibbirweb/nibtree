# Part 53 results: MergeConnector

- Done: `NMergeConnector`, the Swift twin of the web `MergeConnector`, written but **not compiled**: no Swift job
  runs before part 58 (D13). Same props, names and defaults as the web. One canvas draws the column, the ribbons and
  the buttons. Also its story, 8 parity scenarios, `MergeConnectorTests` (7 tests), the harness case and a web adapter
  that turns `apply`, `ignore` and `revert` flags into the three handlers.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The web's `ConnectorRibbon`, `ChunkKind` and `ConnectorColors` are `NConnectorRibbon`, `NChunkKind` and
    `NConnectorColors`; `side` is `NConnectorSide`. `NMergeFrame`, `NDiffFrame` and `NMergeView` use them too.
  - `NMergeGeometry` has only `ribbonPath`. The web's `MergeChunk` and `chunkLineClasses` belong to `NMergeView`.
  - No height of its own, as on the web: a stretching row or a layout gives it one. Its width is 52, or 32 without a
    handler.
  - Each button is a tab stop on the web. Here the column is one, and the arrows, Home and End move between the
    buttons, as in `NFormatToolbar`. The focused button looks like one pointed at.
  - The button under a resting pointer is found again when the ribbons move, so scrolling panes do not leave a wrong
    highlight or tooltip.
  - With all three handlers the buttons are 58 wide and the column cuts them, as worked out from the web's CSS.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NMergeConnector.swift`, `Layout/NMergeConnectorLook.swift`,
    `Logic/NMergeGeometry.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMergeConnector.swift` and
    `Parity/Groups/EditorMergeConnector.swift` (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift`
    (changed).
  - `ui/swift/parity/MergeConnector.json`, `ui/swift/Tests/NibtreeUITests/MergeConnectorTests.swift` and
    `ui/web/src/native/adapters/MergeConnector.svelte` (new).
- Open questions: `EditorNode.swift` is at 291 lines. The next Editor component (part 51) has to split it first.
- For part 58, look first at:
  - `merge-connector-colors`: the fade between red and green (SVG and Core Graphics should mix the same way).
  - `merge-connector-three`: which part of the buttons the column cuts on each side.
  - `merge-connector-flat`: a ribbon with no height is a line by kind, and nothing with a gradient.
  - `merge-connector-edges`: buttons at fractions of a point, and those kept inside the column.
  - Speed of `merge-connector-empty` and `merge-connector-stretched`: the hover, key and focus watches are the first
    cost to cut.
  - By hand in the story: hover and press each button, then Tab to the column and use the arrows and Return.
- CI: see the pull request; only the two frontend jobs run.
- PR: #264 (draft, into `feat/GM-146-swift-ui-library`).
