# Part 16 results: PickList

- Done: `NPickList`, the Swift twin of the web `PickList`, written but **not compiled**: no Swift job runs before part
  58 (D13). Same props as the web: `items`, `label`, `placeholder`, `emptyText`, `query`, `onPick` and `onCancel`. Also
  `NPickModel` (port of `logic/pickModel.ts`), its story, six parity scenarios, `PickListTests` (7 tests) and the
  harness case. No web adapter: JSON holds its props.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The filter is an `NInput` and each item an `NListRow`; a heading and the empty words are one `NTextCanvas` each,
    with their padding as a layout value. The rows are one layout, and get a scroll view once they do not fit.
  - The highlight is computed from the filter. State holds only a move by a key or the pointer (`NPickMove`), which
    counts for the items and filter it was made on.
  - `NInput` has a new internal `passingReturn()`: at rest it leaves Return to the pick list, which picks with it.
    Without it, Return would start editing first.
  - `query` is an optional binding. Without one the list keeps the text itself, as the web's `$bindable("")` does.
  - `50vh` is half of the key window's height, read when the list is laid out.
  - Not in the web: a key's move scrolls the highlighted row into view, and a row that scrolls under a resting pointer
    does not take the highlight.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NPickList.swift`, `Layout/NPickListLook.swift` and
    `Logic/NPickModel.swift` (new); `Components/NInput.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesPickList.swift` (new), `StoriesNavigationLists.swift`,
    `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/PickList.json`, `ui/swift/Tests/NibtreeUITests/PickListTests.swift`.
- Open questions, both from reading the web code, not seen running:
  - `PickList.svelte` never scrolls the highlighted row into view, so arrows can move it out of sight in a long branch
    list. The advisor decides on a web fix.
  - Its row keys are `group:<label>`, so items whose group comes back after another group (A, B, A) should fail with
    Svelte's duplicate key error. The Swift ids use the row's place instead.
  - No scenario shows a list that scrolls: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - The Input scenarios in speed: `NInput` holds one more value.
  - `pick-list-long`: a heading that wraps, a row whose label and description are both cut, and disabled rows.
  - `pick-list-nothing` and `pick-list-empty`: the empty words' place under the filter.
  - By hand in the story: Return, arrows and Escape while typing (SwiftUI must offer them to `onKeyPress` before the
    text field takes them) and at rest after Tab; the tag list scrolls with the arrows, and shrinks when filtered.
- PR: #228 (draft, into `feat/GM-146-swift-ui-library`).
