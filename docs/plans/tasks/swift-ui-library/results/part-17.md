# Part 17 results: ReorderList

- Done: `NReorderList`, the Swift twin of the web `ReorderList`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props as the web: `items`, `itemKey`, `label`, `onReorder`, `row`, `rowLabel`, `canDrop`,
  `dragBy`, `maxHeight`, `onKey`, `heading` and `detail`. Also `NReorder` (port of `logic/reorder.ts`), `NDragScroll`
  (`treeScrollStep` of `logic/treeDrag.ts`, for part 20 too), its story, six parity scenarios, `ReorderListTests` (7
  tests), the harness case and a web adapter (JSON cannot hold the snippets).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One layout places headings, rows and details; one canvas draws the lines, the grips, the focused row and the drop
    line. The box is the list box's (`NListBoxLook`, `NListBoxInside`, and `NListBoxFace`, taken out of `NListBox`).
  - The canvas has the keyboard, beside the rows' views and not around them, so keys in a control stay there.
  - The list is one Tab stop and keeps the focused row by its key, so the focus follows a row that moves. On the web
    each row is a Tab stop.
  - A drag by the grip starts anywhere left of the row's own views, not only on the 10 px dots.
  - While a drag scrolls the list, the landing place follows without the pointer moving; the web waits for a move.
  - `maxHeight` is `NListBoxMaxHeight`: the web type also takes `xlarge`, which its doc leaves out.
  - A row's views do not shrink or wrap, as in `NStack` and `NRow`: long words go in a growing stack, as the app does.
  - The harness reads what an item draws from the slots `row-<id>`, `heading-<id>` and `detail-<id>`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NReorderList.swift`, `Layout/NReorderListLook.swift`,
    `Layout/NReorderListCore.swift` and `Logic/NReorder.swift` (new); `Components/NListBox.swift` and
    `Layout/NListBoxLook.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesReorderList.swift` (new), `StoriesNavigationLists.swift`,
    `Parity/Groups/ListsNode.swift`.
  - `ui/swift/parity/ReorderList.json`, `ui/swift/Tests/NibtreeUITests/ReorderListTests.swift`,
    `ui/web/src/native/adapters/ReorderList.svelte`.
- Open questions:
  - From reading the web code: Alt+Up and Alt+Down do not ask `canDrop`, only a drag does. The Swift side does the
    same, and the app's `moveRow` has to refuse such a move itself. The advisor decides if both should ask.
  - No scenario shows the focused row, a drag or a scrolled list: the web component has no forced states, and
    `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - The grip in every scenario: its glyph (U+22EE) may come from another font in WebKit, with another width.
  - `reorder-list-groups`: the band titles at the box's top corners, and the message box under its row.
  - The ListBox scenarios: their box is now `NListBoxFace`, drawn as before.
  - By hand in the story: drag by the grip and by the row, press a select inside a row, Escape during a drag,
    Option+Up and Option+Down, keys in the message box, and a drag near the edges of the 30 steps.
- PR: #229 (draft, into `feat/GM-146-swift-ui-library`).
