# Part 31 results: CommandPalette

- Done: `NCommandPalette`, the Swift twin of the web `CommandPalette`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, names, defaults and presets as the web, with the eight snippets as closures that
  can be left out. Also `NPaletteHighlight` (port of `logic/paletteHighlight.svelte.ts`), its story, 10 parity
  scenarios (three files), `CommandPaletteTests` (13 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - Put it in an overlay of the window's content: it fills that room. The web's `vh` and `vw` are shares of the room.
  - `step()` and `highlighted()` are on `NCommandPaletteControl`, given with `.control(_:)`, as for `NList`. `field` is
    an `NListField`, which hands the field's keys to an `NList` in `results`.
  - `onpick` gets the item only: read `NSEvent.modifierFlags` for Cmd. `onkeydown` gets the `NSEvent` and returns true
    to keep the key, as for `NCrumbPopup`.
  - Keys come from an event monitor (`NCommandPaletteWatch`) while the field has the keyboard or nothing has it, and
    only while no menu, popover or dialog is over the palette (`NOpenLayers`).
  - Not in the web component: Escape and a press outside give the keyboard back to the view that had it.
  - Rows are `NPaletteRow`s. The list gets a scroll view with lazy rows only once it does not fit.
- Files:
  - In `ui/swift/Sources/NibtreeUI`, new: `Components/NCommandPalette.swift`; `NCommandPaletteLook.swift`,
    `NCommandPaletteLayout.swift`, `NCommandPaletteFieldRow.swift`, `NCommandPaletteList.swift`,
    `NCommandPaletteParts.swift` and `NCommandPaletteWatch.swift` in `Layout/`; `Logic/NPaletteHighlight.swift`.
    Changed: `Logic/NCrumbKey.swift` (`step` is no longer private).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesCommandPalette.swift` and
    `Parity/Groups/OverlaysCommandPalette.swift` (new); `StoriesOverlays.swift`, `Parity/Groups/OverlaysNode.swift` and
    `Parity/Groups/OverlaysDialog.swift` (changed: its `slot` is shared now).
  - `ui/swift/parity/CommandPalette.json`, `CommandPalette.slots.json` and `CommandPalette.wide.json`,
    `ui/swift/Tests/NibtreeUITests/CommandPaletteTests.swift`, `ui/web/src/native/adapters/CommandPalette.svelte` (new).
- Open questions:
  - The web's scopes and hints pass their small font on to plain text in them; `NText` always has its own size.
  - No scenario shows a list that scrolls: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - Whether the default closures of `NCommandPalette.init` (`= { EmptyView() }` for a generic view) compile, the same
    question as for `NDialog`.
  - `command-palette-long`: the web's field text starts after WebKit's 1 point input padding, and the status is cut at
    45% of the field.
  - The two `wide` scenarios are 800 points high, the web page's own height, since `12vh` is a share of the page. The
    page is 1000 wide, so each frame must stay at least 32 points wider than its palette.
  - By hand in the story: typing with the arrows, Ctrl+N and Escape; the disabled command is skipped; the long list
    follows the highlight and a resting pointer does not take it back; Remove keeps the highlight at its place; a press
    outside closes.
- CI: see the pull request; only the two frontend jobs run.
- PR: #244 (draft, into `feat/GM-146-swift-ui-library`).
