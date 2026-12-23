# Part 29 results: CrumbPopup

- Done: `NCrumbPopup`, the Swift twin of the web `CrumbPopup`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web: `entries` (`NCrumbEntry`), `query`, `selected`,
  `placeholder`, `message`, `error`, `note`, `label`, `anchor`, `onpick`, `onkeydown`, `onclose`. Also `NCrumbPlace` and
  `NCrumbKey` (ports of `logic/crumbs.ts`), `NPaletteMove` (`paletteMove`, for part 31 too), its story, 10 parity
  scenarios, `CrumbPopupTests` (12 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the box, the field at rest and the rows. All rows are equally high, so every place is
    arithmetic. Only a floating list too long for its room gets a scroll view, with a lazy canvas per row.
  - `anchor` is the crumb's frame in the room the popup fills (an overlay of the window's content), as `NMenu` takes
    `x` and `y`. It does not need `.nibtreePopovers()`.
  - The keys come from an event monitor while the popup shows (`NCrumbPopupWatch`), before the text field can take
    them, and also when nothing has the keyboard (the web's `strayKeys`). So `onkeydown` gets the `NSEvent`, and
    returns true to keep the key from the list.
  - Not in the web component: with an `anchor`, a press outside the list and its crumb calls `onclose`. The web's
    caller does that itself with `contains`, which a SwiftUI view cannot offer. Escape gives the keyboard back.
  - `onpick` gets the entry only: read `NSEvent.modifierFlags` for Cmd, as for `NPaletteRow`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`, new: `Components/NCrumbPopup.swift`; `NCrumbPopupLook.swift`,
    `NCrumbPopupPaint.swift` and `NCrumbPopupWatch.swift` in `Layout/`; `NCrumbEntry.swift`, `NCrumbKey.swift`,
    `NCrumbPlace.swift` and `NPaletteMove.swift` in `Logic/`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesCrumbPopup.swift` and `Parity/Groups/OverlaysCrumbPopup.swift`
    (new); `StoriesOverlays.swift` and `Parity/Groups/OverlaysNode.swift` (changed).
  - `ui/swift/parity/CrumbPopup.json` and `CrumbPopup.states.json`,
    `ui/swift/Tests/NibtreeUITests/CrumbPopupTests.swift`,
    `ui/web/src/native/adapters/CrumbPopup.svelte` (new).
- Open questions:
  - `NBreadcrumbs.onSelect` gives only a crumb's index, not its frame, which `anchor` needs. The Navigation Bar of the
    native app will need it; the story measures its own button.
  - No scenario shows a list that scrolls: `ImageRenderer` cannot draw a scroll view. The web's thin scrollbar takes
    room from its rows, the system's lies over them.
- For part 58, look first at:
  - `crumb-popup-long` and `crumb-popup-empty`: the field's text starts after WebKit's own 1 point input padding
    (`NCrumbPopupLook.inputPadding`), known from its style sheet, not measured.
  - `crumb-popup-anchor`: the web list is placed in the page, so the frame must start at the page's top left corner.
  - By hand in the story: typing with the arrows, Ctrl+N, Tab and Escape; open "lib" and see row 21 in view; hold
    Down to the end; press outside, and press the crumb again.
- CI: see the pull request; only the two frontend jobs run.
- PR: #242 (draft, into `feat/GM-146-swift-ui-library`).
