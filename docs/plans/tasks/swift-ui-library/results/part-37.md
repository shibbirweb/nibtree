# Part 37 results: SplitGrid

- Done: `NSplitGrid`, the Swift twin of the web `SplitGrid`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props and defaults as the web: `groups`, `splitters`, `look`, `focused`, `onFocus`, and the
  `group` and `splitter` builders. Also its story, 8 parity scenarios (two files), `SplitGridTests` (8 tests), the
  harness case and a web adapter (each group and splitter draws the slot named after its id).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `groups` is a list of the app's own type, which conforms to `NGridGroup` (`id`, `rect`), like `NPaneShare`.
  - One canvas draws every line (over the content), or every rounded panel (behind it), on whole device pixels.
  - Changing `look` keeps the groups' content, so an editor keeps its state: both looks have the same modifiers, and a
    flat group's clip has room to spare, as its content may spill over on the web.
  - `onFocus` hears presses through an event monitor, only while the pointer is over the grid: an editor is an AppKit
    view, whose clicks SwiftUI's gestures do not see. The keyboard entering a group comes from a `FocusState`.
  - A press on a splitter's handle, in a gap, or while a menu, popover or dialog is open focuses no group.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NSplitGrid.swift`, `Layout/NSplitGridLook.swift`,
    `Logic/NSplitGridPlan.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesSplitGrid.swift` and `Parity/Groups/LayoutSplitGrid.swift` (new);
    `StoriesLayout.swift` and `Parity/Groups/LayoutNode.swift` (changed).
  - `ui/swift/parity/SplitGrid.json`, `ui/swift/parity/SplitGrid.layouts.json`,
    `ui/swift/Tests/NibtreeUITests/SplitGridTests.swift`, `ui/web/src/native/adapters/SplitGrid.svelte` (new).
- Open questions:
  - A rounded group at a fractional place has its panel on whole pixels but its content's clip is not rounded, so
    content with its own background could show a soft edge there. No scenario has such a place.
  - Whether `.focused` on a group hears an AppKit editor that gets the keyboard without a click needs a try in the app.
- For part 58, look first at:
  - `split-grid-rounded`: the corners, where the content's background meets the clip.
  - `split-grid-handles`: both handles centered on their lines, over the groups.
  - `split-grid-long-text`: the words wrap after the line's point.
  - By hand in the story: drag both lines, click each group, change the look, and Tab between groups.
- CI: see the pull request; only the two frontend jobs run.
- PR: #250 (draft, into `feat/GM-146-swift-ui-library`).
