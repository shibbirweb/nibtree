# Part 32 results: FindBar

- Done: `NFindBar`, the Swift twin of the web `FindBar`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props, names and defaults as the web. Also `NFindBarLogic` (port of `logic/findBar.ts`), its story, 6
  parity scenarios, `FindBarTests` (12 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the bar, its icons included; only the toggles are a view of their own (`NSearchToggles`). The
    Code section says to use `NIcon`: the canvas draws the same kept bitmaps (`NIconImages`), as `NSearchField` does.
  - `focus(field, select)` is on `NFindBarControl`, given with `.control(_:)`. Asked for just before the bar shows, it
    waits for the bar.
  - `onkeydown` gets the `NSEvent` and the field, and returns true to keep the key, as for `NCommandPalette`.
  - The four bindable props are optional bindings; without one the bar keeps the value itself.
  - Keys come from an event monitor (`NFindBarWatch`) while a field has the keyboard, and not while a menu, popover or
    dialog opened over the bar. `NOpenLayers` got `top(in:)` for that.
- Files:
  - In `ui/swift/Sources/NibtreeUI`, new: `Components/NFindBar.swift`; `NFindBarLook.swift`, `NFindBarGeometry.swift`,
    `NFindBarPaint.swift`, `NFindBarFields.swift` and `NFindBarWatch.swift` in `Layout/`; `Logic/NFindBarLogic.swift`.
    Changed: `Layout/NOpenLayers.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesFindBar.swift` and `Parity/Groups/EditorFindBar.swift` (new);
    `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/FindBar.json`, `ui/swift/Tests/NibtreeUITests/FindBarTests.swift`,
    `ui/web/src/native/adapters/FindBar.svelte` (new).
- Open questions:
  - A click puts the caret at the end of the field's text, not where the pointer is, as in `NInput`.
  - VoiceOver still finds Select All and Exclude in a bar too narrow to show them; the web hides them there too.
- For part 58, look first at:
  - `find-bar-tiny` and `find-bar-shrink`: whether WebKit widens the counter's column for the Replace row's buttons.
    The Swift side says no (CSS gives an item over a flexible column no least width), so they run past the bar's end.
    If the web's field is narrower, the fix is `tools.width` in `NFindBarLook.geometry`.
  - `Binding(get:set:)` in `NFindBar.typed` and `toggles`: the first ones in the library.
  - By hand in the story: typing, Return, Shift+Return, Escape and Tab between the fields; the two Focus buttons;
    clicking previous and next keeps the keyboard in the field.
- CI: see the pull request; only the two frontend jobs run.
- PR: number added after it is opened (draft, into `feat/GM-146-swift-ui-library`).
