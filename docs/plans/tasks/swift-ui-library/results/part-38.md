# Part 38 results: AppHeader

- Done: `NAppHeader`, the Swift twin of the web `AppHeader`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props and defaults as the web: `busy`, `busyTitle`, `look`, `tint`, `windowControls`, and the
  `menuBar`, `start` and `end` builders (`menuBar` and `end` can be left out). Also its story, 9 parity scenarios
  (three files), `AppHeaderTests` (8 tests), the harness case and a web adapter for the three slots.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `NProjectTint` (a preset) and `NProjectGlow` (the gradient) are files of their own: part 39 AppShell paints the
    same glow behind the rounded look.
  - `NShrinkRow` is a new row layout that gives way as CSS flex items with `min-width: 0` do. It asks a child for its
    size in no room to learn whether it can shrink, and only when the row does not fit.
  - `NButton` changed: its label views now sit in an `NShrinkRow`, so callers no longer wrap them in a stack, and a
    squeezed ghost button cuts its truncated label, as on the web. Before, the label was never cut. No other button
    changes.
  - The bar's empty space moves the window from a gesture on the canvas behind everything. An AppKit view would show
    as a placeholder in the parity pictures. A double click does what System Settings says for title bars.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NAppHeader.swift`, `Layout/NAppHeaderLook.swift`,
    `Layout/NProjectGlow.swift`, `Layout/NShrinkRow.swift`, `Presets/NProjectTint.swift`.
  - In `ui/swift/Sources/NibtreeUI` (changed): `Components/NButton.swift`, `Layout/NButtonLook.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesAppHeader.swift` and `Parity/Groups/LayoutAppHeader.swift` (new);
    `StoriesLayout.swift`, `Parity/Groups/LayoutNode.swift` and `Parity/Groups/ActionsNode.swift` (changed).
  - `ui/swift/parity/AppHeader.json`, `AppHeader.looks.json` and `AppHeader.words.json`,
    `ui/swift/Tests/NibtreeUITests/AppHeaderTests.swift`, `ui/web/src/native/adapters/AppHeader.svelte` (new).
- Open questions:
  - A picker whose words alone pass the ghost button's widest size (280) shares a cut from its full width in CSS, but
    from 280 here. No scenario has one.
  - A label text that is not truncated is not clipped in a squeezed ghost button; the web clips it.
  - Moving the window by the gesture needs a try in a real window.
- For part 58, look first at:
  - `button-label-view`, since `NButton`'s label row changed, then `app-header-long-names` and `app-header-no-room`:
    where each picker's words are cut.
  - `app-header-tints` in dark: the glow's steps against WebKit's.
  - `app-header-controls`: the menu row starts at 72, the pickers at 80.
  - By hand in the story: turn on Narrow, drag and double click the last header's empty space, open its menus.
- CI: see the pull request; only the two frontend jobs run.
- PR: #251 (draft, into `feat/GM-146-swift-ui-library`).
