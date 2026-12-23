# Part 24 results: Popover

- Done: `NPopover`, the Swift twin of the web `Popover`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names, defaults and presets as the web: `open`, `label`, `placement`, `align`, `width`,
  `padding`, `textSize`, `layer`, `autofocus`, `trigger` and the content. Also its story, 9 parity scenarios (two
  files), `PopoverTests` (5 place and size tests, 4 closing tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `layer: .anchor`: one layout holds the trigger and the panel, which hangs out of it and takes no room, like the
    web's absolute box. A closed popover is the layout and its trigger only.
  - `layer: .window`: the panel goes up as a preference to the view with `.nibtreePopovers()`, a new public modifier,
    which shows it over everything and keeps it inside. **Every window's content needs it once**: without it a window
    popover does not show. The later menus and `CrumbPopup` can float the same way.
  - A host makes every view below it answer for its popovers, so the parity frames have one only for scenarios with
    an open window popover (`Scenario.floats`); the other components are timed as before.
  - `NPopoverWatch` closes it on Escape and on a press outside, from an AppKit event monitor that lives only while
    the panel shows. The press goes on to what it hit; Escape stops there, except while an input method composes.
  - `autofocus` reuses `NWindowLayerFocus`: Escape gives the keyboard back to the view that had it, not to the
    trigger, since the library's buttons take no focus.
  - A window panel follows its trigger when the page scrolls; the web's stays where it opened.
  - `NPopupBox` now limits its corner radius to half the box: an empty popover is 10 points wide, and Core Graphics
    crashes on corners bigger than that.
- Files:
  - In `ui/swift`, new: `Sources/NibtreeUI/Components/NPopover.swift`, `Sources/NibtreeUI/Logic/NPopoverPlace.swift`,
    `NPopoverLook.swift`, `NPopoverHost.swift` and `NPopoverWatch.swift` in `Sources/NibtreeUI/Layout/`,
    `Sources/NibtreeShowcase/StoriesPopover.swift`, `parity/Popover.json`, `parity/Popover.window.json`,
    `Tests/NibtreeUITests/PopoverTests.swift`.
  - In `ui/swift`, changed: `Sources/NibtreeUI/Layout/NPopupBox.swift`, `Sources/NibtreeShowcase/StoriesOverlays.swift`,
    and `Groups/OverlaysNode.swift`, `ParityRunner.swift`, `LiveWindow.swift`, `Scenario.swift` in
    `Sources/NibtreeShowcase/Parity/`.
  - `ui/web/src/native/adapters/Popover.svelte` (new).
- Open questions:
  - `textSize: .small` reaches SwiftUI's own texts only. On the web a `PopupRow` or `Link` in the panel inherits it;
    the Swift ones draw at the body size. The Keep Awake popover needs that, so a later part should decide how.
  - An `auto` panel is as wide as its content. The web's wraps its words when the trigger's box is narrower than them;
    no scenario shows that, since a Swift layout cannot ask a text for its longest word.
  - `autofocus` sets the focus on the panel and counts on SwiftUI to pass it to the first field. Not proven.
  - A popover inside a window popover's content: a press in the inner panel closes the outer one.
- For part 58, look first at:
  - Whether `NPopoverHost.swift` compiles (preferences and `AnyView` under Swift 6), and the monitor's closure in
    `NPopoverWatch.swift`.
  - The `popover-window-*` pictures on both sides: the web panel is placed in the page, so the frame must start at the
    page's top left corner.
  - By hand in the story: open both panels, press outside, press Escape, scroll the narrow list with Commit Options
    open, and see whether the Author field has the keyboard when it opens.
- CI: see the pull request; only the two frontend jobs run.
- PR: #236 (draft, into `feat/GM-146-swift-ui-library`).
