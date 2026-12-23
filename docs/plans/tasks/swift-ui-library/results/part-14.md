# Part 14 results: ListRegion

- Done: `NListRegion`, the Swift twin of the web `ListRegion`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props as the web: `label`, `role`, `busy`, `activeId`, `paddingY` and the app's keys. Also its
  story, four parity scenarios, `ListRegionTests` (6 tests) and the harness case. No web adapter: JSON holds its props.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The children are one layout that takes the room its parent has left. They get a scroll view once they do not fit,
    and keep it, so folding a group never rebuilds the rows or a commit box between them.
  - The region tells its rows by its role that it has the keyboard (`nibtreeRegionFocused`). `NRow` takes the strong
    color in both roles, `NFileRow` in a listbox and `NSidebarRow` in a tree, as in the web CSS.
  - `NRowTaps` has a third case: in a region a row's click gives the region the keyboard, and a double click never
    delays the single one. An `NRow` still lights up there only when it has an `action`, as on the web.
  - DOM objects became: `focus()` and `reveal()` an `NListRegionControl` passed with `.control(_:)`; the rows' ids
    SwiftUI's own `.id(...)`; `onKeyDown` returns `.handled` for a key it used. `busy` is read as "Loading".
  - Nothing was missing from `Logic/`: the web's `gapValue` is `NSpacing`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NListRegion.swift` and `Layout/NListRegionLook.swift` (new);
    `Layout/NListCore.swift`, `Layout/NFileRowPaint.swift` and the three rows (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesNavigationLists.swift`, `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/ListRegion.json` and `ui/swift/Tests/NibtreeUITests/ListRegionTests.swift`.
- Open questions:
  - `reveal()` scrolls only the region's own scroll view. The web's also scrolls one around the region.
  - VoiceOver gets no active descendant, which SwiftUI does not have: it reads which row is selected.
  - Cmd+A may reach an app as a menu command, not as a key, so `onKeyDown` may not see it (`NList` has `onCommand`).
  - No scenario shows the region focused or scrolling: its web doc lists no forced states, and `ImageRenderer` cannot
    draw a scroll view.
- For part 58, look first at:
  - The Row, FileRow, SidebarRow and List scenarios, in match and speed: the rows' strong color and clicks now read
    the region from the environment too.
  - `list-region-fills`: the region takes the room above the last block, with long names cut.
  - By hand in the story: click a row, then Up and Down; the last rows scroll into view; the selected row is strong
    while the region has the keyboard.
  - By hand with a text field inside a region: selected rows should stay strong while the field has the keyboard
    (`.focused` on a container is taken to mean "in it", like `:focus-within`), and a click on a row should take the
    keyboard from the field.
- PR: #226 (draft, into `feat/GM-146-swift-ui-library`).
