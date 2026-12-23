# Part 18 results: VirtualList

- Done: `NVirtualList`, the Swift twin of the web `VirtualList`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props as the web: `items`, `rowHeight`, `label`, `keepInView`, `reveal`, `height` and `row`;
  `element` is an `NVirtualListControl`. Also its story, seven parity scenarios, `VirtualListTests` (6 tests), the
  harness case and a web adapter (JSON cannot hold the `row` snippet).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - It shares `NListCore`, `NListHost` and `NRowSpans` with `NList`, but not `NListRows`: that one needs a key per
    item, too many to make for 100,000 rows. Rows are known by their index, as on the web.
  - The rows are one layout. They get a scroll view once they do not fit, or from the start for more than 50 rows (or
    more than the set height holds). A list that scrolled once keeps its scroll view, and its place, when it shrinks.
  - A set `height` is exact, however few the rows are. In `NList` it is the most the list takes, as on the web.
  - `reveal: .center` leaves a row in view where it is (`centersHidden`, `onlyHidden`). `NList` still always centers.
  - A row keeps its own height and is not stretched to `rowHeight`, like a child of the web's slot.
  - `NVirtualListControl` has `seen`, `scroll(to:)` and `reveal(_:place:)`: what Tree (part 20) needs to scroll during
    a drag. `seen` is nil while the rows all fit.
  - `height` is the shared `NViewHeight`; its `auto`, which the web type does not have, counts as `fill`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NVirtualList.swift` and `Layout/NVirtualListLook.swift` (new);
    `Layout/NListCore.swift`, `Layout/NListHost.swift` and `Logic/NRowSpans.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesVirtualList.swift` (new), `StoriesNavigationLists.swift`,
    `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/VirtualList.json` and `VirtualList.sizes.json`,
    `ui/swift/Tests/NibtreeUITests/VirtualListTests.swift`, `ui/web/src/native/adapters/VirtualList.svelte`.
- Open questions:
  - The web doc lists three row heights and four heights; its types also take `relaxed`, `xsmall` and `xlarge`. The
    scenarios use some of those. The advisor decides if the doc should list them.
  - No scenario shows a list that scrolls: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - The List tests and its story: `NListHostView.show` now goes through `scroll(to:)`.
  - `virtual-list-fills`: the list takes the room above the last block.
  - `virtual-list-commits`: its rows are a little taller than 24 points, as in the web story, and must not be squeezed.
  - By hand in the story: scroll fast through the 100,000 rows and look for gaps; the buttons bring commit 50,000 to
    the middle, the last one to the end, and go back to the top.
- PR: #230 (draft, into `feat/GM-146-swift-ui-library`).
