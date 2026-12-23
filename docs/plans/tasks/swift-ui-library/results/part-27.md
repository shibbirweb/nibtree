# Part 27 results: ChoiceMenu

- Done: `NChoiceMenu`, the Swift twin of the web `ChoiceMenu`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web: `title`, `status`, `choices` (`NChoiceMenuItem`), `value`
  (a binding) and `onchange`. Also its story, 6 parity scenarios, `ChoiceMenuTests` (7 tests) and the harness case. No
  web adapter: JSON holds every prop.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One layout and one canvas draw the whole menu, as in `NRadioGroup` and `NChoiceList`. The canvas is 4 points wider
    than the menu on both sides, since the separator reaches into the popover's padding.
  - The choice type is new: `NChoice` (of `NChoiceList`) and `NRadioOption` have `danger` or `disabled`, which this
    menu does not.
  - A long title and status share the head as a flex row does: each shrinks in proportion, never under its longest
    word.
  - Up with no choice lit goes to the last one. The web goes to the one before the last, a small web bug.
  - A click gives the menu the keyboard but lights no choice, like the web's `:focus-visible`. Tab into the menu lights
    none either until an arrow is pressed; the web lights the first at once.
  - Picking does not close the popover: its owner does that in `onchange`, as on the web.
- Files, all in `ui/swift`:
  - New: `Sources/NibtreeUI/Components/NChoiceMenu.swift`, `Sources/NibtreeUI/Layout/NChoiceMenuLook.swift`,
    `Sources/NibtreeShowcase/StoriesChoiceMenu.swift`, `parity/ChoiceMenu.json`,
    `Tests/NibtreeUITests/ChoiceMenuTests.swift`.
  - Changed: `StoriesOverlays.swift` and `Parity/Groups/OverlaysNode.swift` in `Sources/NibtreeShowcase/`.
- Open questions:
  - The hover and focus colors are in no scenario, since the web doc lists no `states` for ChoiceMenu.
- For part 58, look first at:
  - `choice-menu-long-text`: the head's two wrapped texts are the likeliest to differ from WebKit.
  - By hand in the story: open Keep Awake, press Tab, the arrows and Return, and check that the keys reach the menu.
- CI: see the pull request; only the two frontend jobs run.
- PR: #240 (draft, into `feat/GM-146-swift-ui-library`).
