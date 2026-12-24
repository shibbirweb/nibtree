# Part 57 results: TerminalView

- Done: `NTerminalView`, the Swift twin of the web `TerminalView`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props, names and defaults as the web. Also its story, 16 parity scenarios in two files,
  `TerminalViewTests` (23 tests), the harness case and a web adapter that writes a scenario's `output` and waits for
  xterm.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `NTerminal` (new, public) stands in for xterm's `Terminal`: an engine of our own, as the package has no
    dependencies and `ImageRenderer` cannot draw another library's view. It has the colors, scrollback, full-screen
    programs, new wrapping at another width, selection, keys, pastes, pointer reports and input methods.
  - `onready` gets the `NTerminal`: `write`, `input`, `paste`, `clear`, `scroll(by:)`, `selectedText`, `fontSize`,
    `onbell`, `ontitle` and `onkey` (true keeps a key). `.terminal(_:)` shows one the app made, which outlives the view.
  - With `onready`, `oninput` or `onresize` it is a live AppKit view. Without them a canvas draws the text; the
    scenarios use that. Both draw with `NTerminalViewLook`.
  - Cells are sized as in xterm's DOM renderer: 15 points high with Menlo 13, from the rounded ascent and descent. The
    app's own screenshot has 36 pixel rows at line height 1.2, which fits only that.
- Files (under `ui/swift`):
  - New in `Sources/NibtreeUI`: `Components/NTerminalView.swift` and `NTerminal.swift`; `Logic/NTerminalCell.swift`,
    `NTerminalParser.swift`, `NTerminalGrid.swift`, `NTerminalReflow.swift`, `NTerminalCore.swift`,
    `NTerminalCommands.swift`, `NTerminalModes.swift`, `NTerminalKey.swift` and `NTerminalSelection.swift`;
    `Layout/NTerminalInk.swift`, `NTerminalViewLook.swift`, `NTerminalStill.swift`, `NTerminalSurfaceView.swift`,
    `NTerminalSurfacePointer.swift` and `NTerminalSurfaceInput.swift`.
  - Changed there: `Components/NTerminalScreen.swift` (it can show a terminal's canvas under its words).
  - `Sources/NibtreeShowcase`: `StoriesTerminalView.swift` and `Parity/Groups/EditorTerminalView.swift` (new);
    `StoriesNavigation.swift`, `Parity/Groups/EditorNode.swift` and `EditorNodeView.swift` (changed).
  - `parity/TerminalView.json`, `parity/TerminalView.output.json`, `Tests/NibtreeUITests/TerminalViewTests.swift`, and
    `ui/web/src/native/adapters/TerminalView.svelte` (new).
- Differences from the web that no scenario shows:
  - The rows fit inside the padding. By my reading of the fit addon, the web counts the padding as room, so at
    `medium` (240) it gets 16 rows and cuts the last one off; here there are 15. Not checked in a browser.
  - Links (OSC 8), pictures, changes to the palette and a blinking cursor are left out.
  - Emoji are one cell wide, as in the web component. The app loads xterm's Unicode 11 addon for two.
  - A double click selects a word on its own row only. Shift keeps the pointer from a program that listens to it.
- Open questions: should the web's `TerminalView` keep its last row whole too? It needs a fit that leaves the padding
  out.
- For part 58, look first at:
  - Compile errors in `NTerminalSurfaceInput.swift` (`NSTextInputClient`), `NTerminal.swift` (`@Observable` with ignored
    properties) and `NTerminalStill.swift`.
  - `terminal-view-code`: the cell size. If rows drift down or columns to the right, it is `NTerminalMetrics`.
  - `terminal-view-styles` (where the lines under and through words lie), `terminal-view-wide` (fallback fonts) and
    `terminal-view-ligatures` (Core Text may drop them because of the letter spacing).
  - By hand in the story: type, select and copy, an accent by holding a key, Many Lines and the scroll bar, resize. Then
    a real shell with vim, less and htop, which no test here covers.
- CI: only the two frontend jobs run; see the pull request.
- PR: #270 (draft, into `feat/GM-146-swift-ui-library`).
