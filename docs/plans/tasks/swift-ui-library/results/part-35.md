# Part 35 results: TabStrip

- Done: `NTabStrip`, the Swift twin of the web `TabStrip`, written but **not compiled**: no Swift job runs before part
  58 (D13). Same props and defaults as the web, with `doubleAction` for `ondblclick`, as in `NEditorTab`. Also its
  story, 9 parity scenarios (two files), `TabStripTests` (12 tests), the harness case and a web adapter (`closable`
  and `addable` stand for `onclose` and `onnew`, and the `trailing` slot).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The strip scrolls itself: its layout moves the tabs by an offset. A scroll view is an AppKit view, costs many times
    the tabs, and `ImageRenderer` cannot draw it, so a scrolled strip has a scenario now.
  - The wheel, right click, middle click and Escape during a drag come from one event monitor, which runs only while
    the pointer is over the strip or a tab is dragged.
  - The dragged tab is a second `NEditorTab` over the strip and its own place stays empty, so it follows the pointer
    without redrawing the strip while the others slide.
  - `onNew` and `onContextMenu` get the spot in the window for an `NMenu`: under the +, and at the right click.
  - `NEditorTab` had two tap gestures, which hold back a single click until a double one is ruled out. It now has one
    and counts the clicks, so a tab opens at once, as on the web.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NTabStrip.swift`, `Layout/NTabStripCore.swift`,
    `Layout/NTabStripLook.swift`, `Layout/NTabStripParts.swift`, `Logic/NTabDrag.swift`, `Logic/NTabStripPlan.swift`;
    `Components/NEditorTab.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesTabStrip.swift` and `Parity/Groups/NavigationTabStrip.swift` (new);
    `StoriesNavigation.swift` and `Parity/Groups/NavigationNode.swift` (changed).
  - `ui/swift/parity/TabStrip.json`, `ui/swift/parity/TabStrip.layouts.json`,
    `ui/swift/Tests/NibtreeUITests/TabStripTests.swift`, `ui/web/src/native/adapters/TabStrip.svelte` (new).
- Open questions:
  - The tabs cannot be reached with the Tab key: `NEditorTab` takes no keyboard focus. On the web each is a button.
  - No scenario shows a drag or the hovered +: no prop sets them, and the web doc lists no `states`.
- For part 58, look first at:
  - `tab-strip-scrolled`: the offset is rounded to whole points, as WebKit seems to do; half a point off shows here.
  - `tab-strip-wrap`: the last row's bottom lines lie under the strip's own line.
  - `tab-strip-single`: the long name shrinks to the strip's width.
  - By hand in the story: drag in one row, near its edges and across wrapped rows, Escape during a drag, the wheel,
    middle and right click, a double click on the preview tab.
- CI: see the pull request; only the two frontend jobs run.
- PR: #248 (draft, into `feat/GM-146-swift-ui-library`).
