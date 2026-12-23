# Part 28 results: MenuBar

- Done: `NMenuBar`, the Swift twin of the web `MenuBar`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web: `menus` (`NMenuBarMenu`: `label`, `items`, `strong`),
  `label` (`Menu bar`) and `surface` (`NMenuBarSurface`: `panel`, `none`). Also its story, 5 parity scenarios,
  `MenuBarTests` (6 tests) and the harness case. No web adapter: JSON holds every prop a closed bar draws.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - No logic file: `NRoving` already does what the web's `stepMenu` does, and the keys are `NMenuBarLook.move(for:)`.
  - One canvas draws the bar and every name. The names' places come from their widths alone, so the open menu's mark
    needs no layout first.
  - The menu goes up to the view with `.nibtreePopovers()` through `NMenuMark`, as for `NMenuButton`. Each opened
    menu gets an `NMenuWatch` of its own: with a shared one, the closing menu could stop the next one's.
  - The bar takes the focus as a button does (`interactions: .activate`): with the Tab key, never by a click. So
    there is no focus to give back when a menu closes, unlike on the web.
  - The bar takes the width on offer, as a CSS block, and its names' width in a row. Names that do not fit are drawn
    past its end, as on the web.
- Files, all in `ui/swift`:
  - New: `Sources/NibtreeUI/Components/NMenuBar.swift`, `Sources/NibtreeUI/Layout/NMenuBarLook.swift`,
    `Sources/NibtreeShowcase/StoriesMenuBar.swift`, `parity/MenuBar.json`, `Tests/NibtreeUITests/MenuBarTests.swift`.
  - Changed: `StoriesOverlays.swift` and `Parity/Groups/OverlaysNode.swift` in `Sources/NibtreeShowcase/`.
- Open questions:
  - No scenario shows an open menu or the hover, focus and open colors: no prop opens a menu, and the web doc lists no
    `states` for MenuBar. They need a look by hand.
  - `.activate` takes the Tab key only when macOS "Keyboard navigation" is on, as for system buttons.
- For part 58, look first at:
  - `menu-bar-row`, where the bar starts at a fractional place, and `menu-bar-long`, whose names pass the bar's end.
  - By hand in the story: open File, point at Edit and View, press Left and Right around both ends, click the open
    name again, click outside, press Escape, run an item.
  - Whether the new menu listens to the keys right after a switch: its mark is replaced through `.id`.
- CI: see the pull request; only the two frontend jobs run.
- PR: #241 (draft, into `feat/GM-146-swift-ui-library`).
