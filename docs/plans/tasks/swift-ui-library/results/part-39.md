# Part 39 results: AppShell

- Done: `NAppShell`, the Swift twin of the web `AppShell`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props and defaults as the web: `look`, `tint`, `height`, `sidebarWidth`, `rightWidth`,
  `bottomHeight`, the three handle labels, `bottomHidden`, `oncommit`, and the nine slots (only `editor` is required).
  Also its story, 12 parity scenarios (three files), `AppShellTests` (10 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - A slot is left out when it is not given or when its builder is an `if` that does not hold (`NSlot`), so the app
    opens and closes panels with a plain `if`, as the web passes `undefined`.
  - One layout places everything from `NShellPlan` (the web's `shellLayout.ts` and the CSS). Two canvases draw the
    window color with the glow, and the lines or rounded panels.
  - The sizes are optional bindings: without one the shell keeps the size itself, like a web `$bindable` left unbound.
  - The hidden bottom panel stays mounted at the size it opens with, under the window's bottom edge, so a terminal in
    it keeps its rows.
  - The web's CSS reaches into the shell's children in the rounded look. Here an environment value does that
    (`nibtreeInShellFrame`): `NActivityBar` draws no fill or line, `NNotice` has round corners and no line.
  - `NResizeHandle` has a new internal `shownSize`: a drag starts from the size shown when the window's limits cut the
    stored one.
  - The handles are made when the pointer first enters the shell (or for VoiceOver), as in `NSplitPane`.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NAppShell.swift`, `Layout/NAppShellLook.swift`,
    `Logic/NShellPlan.swift`.
  - In `ui/swift/Sources/NibtreeUI` (changed): `Components/NActivityBar.swift`, `Components/NNotice.swift`,
    `Components/NResizeHandle.swift`, `Layout/NActivityBarPaint.swift`, `Layout/NNoticeLook.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesAppShell.swift` and `Parity/Groups/LayoutAppShell.swift` (new);
    `StoriesLayout.swift` and `Parity/Groups/LayoutNode.swift` (changed).
  - `ui/swift/parity/AppShell.json`, `AppShell.limits.json` and `AppShell.looks.json`,
    `ui/swift/Tests/NibtreeUITests/AppShellTests.swift`, `ui/web/src/native/adapters/AppShell.svelte` (new).
- Open questions:
  - A banner that is not an `NNotice` gets the gaps in the rounded look, but must round its own corners.
  - The last point of a rounded gap does not take the pointer: the handle's area is 5 points, the gap 6.
  - `LayoutNode.swift` is at 293 lines: the next Layout component needs a second file.
- For part 58, look first at:
  - The build of `NAppShell`'s init (nine builders with defaults) and `NSlot`'s casts.
  - `activity-bar-sides` and the `notice-*` scenarios, match and speed, since those two components changed.
  - `app-shell-rounded` and `app-shell-banners`: the corners, the gaps, and the bars on the glow.
  - `app-shell-empty-slots`: an empty `banners` slot takes no room.
  - By hand in the story: drag both edges, close panels from the bars, hide the terminal, change the look.
- CI: see the pull request; only the two frontend jobs run.
- PR: #252 (draft, into `feat/GM-146-swift-ui-library`).
