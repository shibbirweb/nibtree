# Part 26 results: MenuButton

- Done: `NMenuButton`, the Swift twin of the web `MenuButton`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, names and defaults as the web: `items`, `label`, `icon` (`more`), `text`,
  `alignEnd`, `disabled`. Also its story, 5 parity scenarios (two files), `MenuButtonTests` (3 tests) and the harness
  case. No web adapter: JSON holds every prop a closed menu button draws.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - No `NMenuButtonLook.swift`: the button is a real `NButton` or `NIconButton`, so it has no size or drawing of its
    own. The menu's place is `NMenuPlace.point(below:alignEnd:)`, which `NSplitButton` now uses too.
  - `NMenuWatch.isMouseClick` holds the "opened without the mouse" rule that was inside `NSplitButton`. `NChoiceMenu`
    (part 27) can use both.
  - The menu goes up to the view with `.nibtreePopovers()` through `NMenuMark`, as for `NSplitButton`. Without the
    host the button opens nothing.
  - A click on the button while its menu is open closes it. On the web the press closes the menu and the click opens
    it again, the small web bug part 11 noted.
  - VoiceOver hears "expanded" or "collapsed" (the web's `aria-expanded`). With `text`, `label` names only the menu,
    as on the web.
- Files:
  - In `ui/swift`, new: `Sources/NibtreeUI/Components/NMenuButton.swift`,
    `Sources/NibtreeShowcase/StoriesMenuButton.swift`, `parity/MenuButton.json`, `parity/MenuButton.states.json`,
    `Tests/NibtreeUITests/MenuButtonTests.swift`.
  - In `ui/swift`, changed: `NSplitButton.swift`, `NMenuWatch.swift` and `NMenuPlace.swift` in `Sources/NibtreeUI/`;
    `StoriesOverlays.swift` and `Parity/Groups/OverlaysNode.swift` in `Sources/NibtreeShowcase/`.
- Open questions:
  - No scenario shows the open menu, or the icon button's pressed look while it is open, since no prop opens it. It
    needs a look by hand.
- For part 58, look first at:
  - Whether the open menu's mark, in an `.overlay` of the button, reaches the host: `NSplitButton` puts it in its own
    layout instead.
  - Speed against `Button.json` and `IconButton.json`: the overlay and the VoiceOver value are the only extra cost.
  - By hand in the story: open each menu, click its button again, click outside, run an item, press Escape.
- CI: see the pull request; only the two frontend jobs run.
- PR: #239 (draft, into `feat/GM-146-swift-ui-library`).
