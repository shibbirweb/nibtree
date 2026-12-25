# Part 34 results: PeekPanel

- Done: `NPeekPanel`, the Swift twin of the web `PeekPanel`, written but **not compiled**: no Swift job runs before part
  58 (D13). Same props, names and defaults as the web. Also its story, 7 parity scenarios, `PeekPanelTests` (8 tests),
  the harness case and a web adapter that passes the `actions` slot.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the band, its three lines, the title and the detail; one layout places it, the content and the
    actions. The content is an `NStackLayout` column, so a view that grows (`NPatchView`) fills the height.
  - `children` is the first closure (`content`), `actions` the second. A panel without buttons leaves `actions` out.
  - `height` has its own enum, `NPeekPanelHeight`, since the web's type leaves `fill` out.
  - Escape is `.onExitCommand`, not a key press handler, which could take the key before a field inside the panel uses
    it. This stands for the web's `defaultPrevented` check.
  - The header shrinks as the web's flex row does: the detail to nothing, compact buttons to 24 points, never the title.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NPeekPanel.swift`, `Layout/NPeekPanelLook.swift`,
    `Logic/NPeekPanelLogic.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesPeekPanel.swift` and `Parity/Groups/EditorPeekPanel.swift` (new);
    `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/PeekPanel.json`, `ui/swift/Tests/NibtreeUITests/PeekPanelTests.swift`,
    `ui/web/src/native/adapters/PeekPanel.svelte` (new).
- Open questions:
  - Escape needs the keyboard inside the panel. `NIconButton` does not take it, so after a click on a header button
    Escape does not close the panel, where the web's focused button does.
  - The web story shows a DiffView; the Swift story and scenarios use `NPatchView` until part 52.
- For part 58, look first at:
  - `peek-panel-long-detail`: where the detail is cut depends on the buttons shrinking from 28 to 24 points.
  - `peek-panel-long-title`: the title runs under the panel's edge and the buttons are pushed out, on the web too.
  - `peek-panel-added`: the patch fills the panel down to the line below.
  - By hand in the story: Escape with the patch's text selected should show "Escape".
- CI: see the pull request; only the two frontend jobs run.
- PR: #247 (draft, into `feat/GM-146-swift-ui-library`).
