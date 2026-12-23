# Part 25 results: Menu

- Done: `NMenu`, the Swift twin of the web `Menu`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props, names and defaults as the web: `items`, `x`, `y`, `alignEnd`, `keyboard`, `label`, `onclose`,
  `onstep`. Items are `NMenuItem` (`.command(NMenuCommand)`, `.submenu(NMenuSubmenu)`, `.separator`). Also its
  story, 9 parity scenarios, `MenuTests` (8 key and pointer tests, 4 place and size tests, 3 event tests), the
  harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The caller puts the menu in an overlay of the window's content, as for `NWindowLayer` and `NToastHost`. It fills
    that room but draws and takes clicks only on the menu; `x` and `y` count from the room's top left. An open menu
    inside a small view (`NMenuButton`, part 26) must be sent up to the window, as `NPopoverHost` does for a panel.
  - One `NMenu` draws its submenus too: `NMenuPath` holds the open rows and the lit row of each, so the keys, the
    pointer and closing are plain logic with tests. On the web each submenu is a menu of its own.
  - The keys come from an AppKit event monitor (`NMenuWatch`), not from the focus: the view with the keyboard keeps
    it, as under a system menu, and `restoreFocus` needs nothing from most owners. Other keys typed alone stop at the
    menu, so they do not change the text under it; shortcuts with Command or Control go on.
  - A press outside goes on to what it hit, as on the web. A right click on the menu stops there.
  - Up with nothing lit goes to the last item. The web's `stepHighlight(items, -1, -1)` goes to the last but one,
    which looks like a small web bug; it is not changed here.
  - Each menu is one canvas. It becomes a scroll view only when the room is too short for its rows.
- Files:
  - In `ui/swift`, new: `Sources/NibtreeUI/Components/NMenu.swift`; `NMenuItem.swift`, `NMenuPath.swift` and
    `NMenuPlace.swift` in `Sources/NibtreeUI/Logic/`; `NMenuLook.swift`, `NMenuPanel.swift` and `NMenuWatch.swift` in
    `Sources/NibtreeUI/Layout/`; `Sources/NibtreeShowcase/StoriesMenu.swift`, `parity/Menu.json`,
    `Tests/NibtreeUITests/MenuTests.swift`.
  - In `ui/swift`, changed: `Sources/NibtreeUI/Layout/NPopoverWatch.swift` (its window point is now a shared
    function), `Sources/NibtreeShowcase/StoriesOverlays.swift`, and `Groups/OverlaysNode.swift` and `Scenario.swift`
    in `Sources/NibtreeShowcase/Parity/`.
  - `ui/web/src/native/adapters/Menu.svelte` (new).
- Open questions:
  - No scenario shows an open submenu or a menu that scrolls: no prop opens a submenu, and the web cuts a menu to
    the browser window, not to the scenario's frame. Both need a look by hand.
  - In a menu that scrolls, the keys can light a row out of view. The web does the same.
  - The menu listens to the window with the keyboard. One opened by a right click in a window behind it would listen
    to the wrong window.
- For part 58, look first at:
  - Whether `NMenu.swift` compiles: its `body` sets the watch's callbacks before an explicit `return`.
  - `menu-long`, at a fractional place, and `menu-align-end`, whose left edge is fractional: the box is drawn on
    whole pixels and the words at their exact spot.
  - By hand in the story: hover Copy, move into its submenu, run an item; the arrows, Escape and a letter; a click
    outside; a click on the desktop.
- CI: see the pull request; only the two frontend jobs run.
- PR: #237 (draft, into `feat/GM-146-swift-ui-library`).
