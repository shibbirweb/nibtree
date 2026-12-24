# Part 56 results: TerminalScreen

- Done: `NTerminalScreen`, the Swift twin of the web `TerminalScreen`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, names and defaults as the web, except `element` (below). Also its story, 13 parity
  scenarios, `TerminalScreenTests` (10 tests), the harness case and a web adapter for `onretry`.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `onready` gets an `NSView` inside the screen's padding, on the next turn of the main queue, and may return a
    cleanup. It is also the web's bindable `element`. What the app puts in it fills it.
  - `ligatures` go to a terminal view that is an `NTerminalSurface` (new, public). On the web, CSS does it.
  - One canvas draws the background, the icon and the words. With an `onready` the words get a canvas of their own over
    the terminal. The failed detail becomes a SwiftUI text, to select it, once the pointer is over the screen.
  - While failed, clicks do not reach the terminal under the message, but it keeps the keyboard, as on the web.
  - A hidden screen keeps its terminal at its size, so nothing in it wraps anew.
  - `onfocusin` watches the window's first responder and tells when it lies on the screen, so a find bar's field counts
    too. `oncontextmenu` uses `NDiffFrameMenu`.
  - `id` is the accessibility identifier.
- Files (under `ui/swift`):
  - New in `Sources/NibtreeUI`: `Components/NTerminalScreen.swift`; `Logic/NTerminalScreenPlan.swift`;
    `Layout/NTerminalScreenLook.swift`, `NTerminalScreenParts.swift` and `NTerminalScreenHost.swift`.
  - Changed there: `Layout/NElementView.swift` (the class is no longer final).
  - `Sources/NibtreeShowcase`: `StoriesTerminalScreen.swift` and `Parity/Groups/EditorTerminalScreen.swift` (new);
    `StoriesNavigation.swift`, `Parity/Groups/EditorNode.swift`, `EditorNodeView.swift` and `EditorNodeLines.swift`
    (changed: two props structs moved there from `EditorNode.swift`).
  - `parity/TerminalScreen.json`, `Tests/NibtreeUITests/TerminalScreenTests.swift`, and
    `ui/web/src/native/adapters/TerminalScreen.svelte` (new).
- Differences from the web that no scenario shows:
  - The drop outline and the bell lie over every overlay. On the web a `FloatingFindBar` (`z-index: 2`) is above them.
  - A stack keeps a gap for a hidden screen, as for a hidden `NElementHost`.
  - The failed message is not announced on its own, as the web's `role="alert"` is.
- Open questions: none.
- For part 57: `EditorNode.swift` has 278 lines, so `NTerminalView`'s case has to stay under 22. Its terminal view can
  be an `NTerminalSurface`, put in the element that `onready` gets.
- For part 58, look first at:
  - Compile errors in `NTerminalScreenHost.swift`: the subclass of `NElementView`, and the key path to the window's
    `firstResponder` in `observe`.
  - `terminal-screen-failed-long` and `terminal-screen-failed-narrow`: where the lines break, also inside the long word.
  - `terminal-screen-starting-long`: the wrapped words beside the spinner.
  - `terminal-screen-failed-empty`: the gap an empty message keeps.
  - By hand in the story: ring the bell, turn on the outline, right-click, click in the text, hide and show, and select
    the failed detail (its words must not move when the pointer enters).
- CI: see the pull request; only the two frontend jobs run.
- PR: #269 (draft, into `feat/GM-146-swift-ui-library`).
