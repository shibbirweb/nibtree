# Part 13 results: List

- Done: `NList`, the Swift twin of the web `List`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props as the web, with its keys, selection, folding, set heights, `virtual`, `measure`, `field`,
  `follow` and `onNearEnd`. Also its story, eight parity scenarios, `ListTests` (8 tests), `ListKeysTests` (11 tests),
  the harness case and a web adapter (`field: true` stands for the field, and an item's `row` adds props to its row).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The rows are one layout. They get a scroll view once they do not fit, or from the start for a virtual list of more
    than 50 rows (or taller than its set height).
  - An AppKit view over the rows (`NListHost`) follows the scrolling, scrolls to a row and hears right clicks, since
    SwiftUI on macOS 14 cannot. It is made only when the list scrolls, has `onContextMenu`, or was used with keys.
  - `NRow`, `NFileRow` and `NSidebarRow` changed. In a list they hand their clicks to it (`NRowTaps`) and take the
    strong selected color while it has the keyboard. `NRow` also lights up without an action there. Anywhere, a
    selected `NRow` now shows its actions, as the web's does; that was missing.
  - DOM objects became: `field` an `NListField` plus `.nibtreeListField(_:)` on the field; `focus()` and `reveal()` an
    `NListControl` passed with `.control(_:)`; `onActivate` reads `NSEvent.modifierFlags`; `onContextMenu` gets the
    item, the spot in the window and whether a key asked.
  - `NViewHeight` and `NRowHeight` are shared presets for the next lists. `NRowSpans` can serve VirtualList.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NList.swift`; `NListLook.swift`, `NListActions.swift`,
    `NListCore.swift`, `NListHost.swift` and `NListControl.swift` in `Layout`; `Logic/NListKeys.swift` and
    `Logic/NRowSpans.swift`; `Presets/NViewHeight.swift`; the three rows and their look or paint files.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesNavigationLists.swift`, `Stories.swift`, `Parity/Scenario.swift`,
    `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/List.json` and `List.rows.json`; `ListTests.swift` and `ListKeysTests.swift` in
    `ui/swift/Tests/NibtreeUITests`; `ui/web/src/native/adapters/List.svelte`.
- Open questions:
  - A virtual row does not stretch to the list's row height as the web's does: `virtual` must match the row's own.
  - `NRow` does not shorten a long `NText(truncate:)` in it (its layout never shrinks its content), so the long-name
    scenario uses `NFileRow`. The lists of the app need this in `NRow`; it belongs to no part yet.
  - VoiceOver reads the rows and which is selected, but cannot select one: only clicks and keys do.
  - No scenario shows a list that scrolls: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - The Row, FileRow and SidebarRow scenarios, in match and speed: each row now reads its list from the environment.
  - Speed of `list-plain` and `list-field-enters`, the smallest lists: each has a focus state and four states.
  - `list-driven`: the first row after the heading is highlighted in the strong color.
  - By hand in the story: click then arrows, Cmd and Shift clicks, Cmd+A; arrows and Return typed in the filter field
    (SwiftUI must offer them to `onKeyPress` before the text field takes them); the long list scrolls with the
    selection and loads more; an opened entry stays in view; the console stays at the bottom until scrolled up.
- PR: #225 (draft, into `feat/GM-146-swift-ui-library`).
