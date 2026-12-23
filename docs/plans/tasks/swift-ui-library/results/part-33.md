# Part 33 results: FloatingFindBar

- Done: `NFloatingFindBar`, the Swift twin of the web `FloatingFindBar`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, names and defaults as the web. Also its story, 7 parity scenarios,
  `FloatingFindBarTests` (11 tests) and the harness case. No web adapter: JSON holds every prop, and the parity frame is
  positioned, so the web's bar lands in its corner.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - Put it in an overlay of the view: it takes the whole room and draws the bar in the corner, as `NCornerCard` does.
    Clicks beside the bar are meant to reach the view.
  - One canvas draws the box, its shadow, the field, the counter and the buttons, with the kept icon bitmaps
    (`NIconImages`); only the toggles are a view of their own (`NSearchToggles`), as in `NFindBar`.
  - The web's bindable `element` is an `NFindBarControl`, given with `.control(_:)`; `focus(.find, select:)` is the only
    field it has, and `.replace` goes there too.
  - `onkeydown` gets the `NSEvent` and returns true to keep the key.
  - The field at rest, the field being edited and the key monitor are `NFindBar`'s (`NFindBarRest`, `NFindBarInput`,
    `NFindBarWatch`). `NFindBarInput` got an optional `prompt`, since the placeholder here is "Find", not the label.
  - Not in the web component: Return and Escape are left to an input method that is composing text, and a click on the
    magnifier starts editing.
- Files:
  - In `ui/swift/Sources/NibtreeUI`, new: `Components/NFloatingFindBar.swift`; `NFloatingFindBarLook.swift` and
    `NFloatingFindBarPaint.swift` in `Layout/`; `Logic/NFloatingFindBarLogic.swift`. Changed:
    `Layout/NFindBarFields.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesFloatingFindBar.swift` and
    `Parity/Groups/EditorFloatingFindBar.swift` (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift`
    (changed).
  - `ui/swift/parity/FloatingFindBar.json`, `ui/swift/Tests/NibtreeUITests/FloatingFindBarTests.swift` (new).
- Open questions:
  - A click puts the caret at the end of the field's text, not where the pointer is, as in `NInput` and `NFindBar`.
  - VoiceOver is not told that a field with a problem is invalid (`aria-invalid`), nor of a changed counter
    (`aria-live`).
- For part 58, look first at:
  - `floating-find-bar-narrow-long`: the counter shrinks to its least width there and its words run over the previous
    button, on the web too. If the field's width differs, look at `NFloatingFindBarLogic.widths`.
  - `floating-find-bar-long`: the bar's width has a fraction there, so its left edge tests the rounding to pixels.
  - By hand in the story: typing, Return, Shift+Return and Escape; Find opens the bar with its text selected; the
    buttons keep the keyboard in the field; closing with the pointer on Close leaves no tooltip behind.
- CI: see the pull request; only the two frontend jobs run.
- PR: not opened yet (into `feat/GM-146-swift-ui-library`).
