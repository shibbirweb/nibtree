# Part 11 results: SplitButton

- Done: `NSplitButton`, the Swift twin of the web `SplitButton`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, defaults and presets as the web: the text (unlabelled, as in `NButton`), `items`,
  `menuLabel`, `variant`, `size`, `icon`, `disabled`, `actionDisabled`, `title`, and `action` for `onclick`. Also its
  story, 7 parity scenarios (two files), `SplitButtonTests` (3 look and size tests, 1 click test)
  and the harness case. No web adapter: JSON holds every prop a closed split button draws.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The two halves are real `NButton`s. `NButtonLook.joined` squares the corners on the side that touches the other
    half, and `NButton`'s initializer from a look is now internal instead of private.
  - The menu goes up to the view with `.nibtreePopovers()`, the same host as the window popovers. `NMenuMark` does
    it for any button: `NMenuButton` (part 26) and `NChoiceMenu` (part 27) can use it as it is. Without the host the
    arrow opens nothing.
  - A click on the arrow while the menu is open closes it. On the web the press closes the menu and the click then
    opens it again, though `toggle` means to close it; this looks like a small web bug and is not changed here.
  - Opened without the mouse (VoiceOver), the menu starts on its first item, as the web's `event.detail === 0`.
- Files:
  - In `ui/swift`, new: `Sources/NibtreeUI/Components/NSplitButton.swift`; `NSplitButtonLook.swift` and
    `NMenuMark.swift` in `Sources/NibtreeUI/Layout/`; `Sources/NibtreeShowcase/StoriesSplitButton.swift`,
    `parity/SplitButton.json`, `parity/SplitButton.states.json`, `Tests/NibtreeUITests/SplitButtonTests.swift`.
  - In `ui/swift`, changed: `NButton.swift`, `NMenu.swift` and `NPopover.swift` in `Sources/NibtreeUI/Components/`;
    `NButtonFace.swift`, `NButtonLook.swift`, `NMenuWatch.swift` and `NPopoverHost.swift` in
    `Sources/NibtreeUI/Layout/`; `Stories.swift`, `Parity/Groups/ActionsNode.swift` and `OverlaysNode.swift` in
    `Sources/NibtreeShowcase/`.
- Open questions:
  - No scenario shows the open menu, since no prop opens it. It needs a look by hand.
  - VoiceOver is not told whether the menu is open (the web's `aria-expanded`).
- For part 58, look first at:
  - `NPopoverHost.swift`: a float's panel is now a main actor closure that gets the trigger's place. Run the
    `popover-window-*` scenarios and `PopoverTests` again, and `Button.json`, whose outline code moved.
  - The gap between the halves: the main half has a fractional width, so its right edge can be blurred by a pixel
    column where WebKit's is sharp.
  - By hand in the story: open the menu, click the arrow again, click outside, run an item, press Escape.
- CI: see the pull request; only the two frontend jobs run.
- PR: #238 (draft, into `feat/GM-146-swift-ui-library`).
