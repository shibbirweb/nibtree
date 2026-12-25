# Part 22 results: DataTable

- Done: `NDataTable`, the Swift twin of the web `DataTable`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Every prop of the web component, with the same defaults: `columns`, `rows`, `rowKey`, `label`,
  `rowHeight`, `height`, `selected`, `leadWidth`, `strong`, `field`, `lead`, `cell`, `empty`, `onOpen`,
  `onContextMenu`, `onNearEnd`. Also its story, 13 parity scenarios, `DataTableTests` (7 tests), the harness case and
  a web adapter (JSON cannot hold the snippets).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - It is a header canvas over an `NList(virtual:)`, which owns the keys, the selection and the scrolling. A row is
    one canvas for its color and plain words; the views of `lead` and `cell` go on top of it.
  - Without `cell`, a row shows the value under each column's id: a dictionary's, or the property of that name, read
    with `Mirror` (`cellText` of `logic/table.ts`).
  - `focus()` and `reveal()` are on the list's `NListControl`, passed with `.control(_:)`. `onContextMenu` gets the
    row and the spot in the window.
  - There are four inits: values only, `cell`, `lead` with `cell`, and one with every part, where a nil `lead` or
    `cell` leaves it out. Only the last one takes `empty`.
  - Kept from the web: `strong` shows only on a first `fill` column after a lead; plain words that do not fit end in
    an ellipsis in a named column and are cut off in a `fill` one; without a lead, the first header label starts 8
    points before its column; the header's right padding is 10 points more than a row's.
  - The views of `cell` do not take the column's `tone`, `mono`, `small` or the row's bold: an `NText` has its own
    style. Icons without a tone do take the column's. An `NText` that does not fit is cut off, or shortened with
    `truncate`; it never wraps.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NDataTable.swift`, `Layout/NDataTableLook.swift`,
    `Layout/NDataTableLayout.swift` and `Logic/NDataTableColumns.swift` (new); `Layout/NTableLayout.swift` (its
    `natural` is no longer private).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesDataTable.swift`, `Parity/Groups/ListsDataTable.swift` (new);
    `StoriesNavigationLists.swift`, `Parity/Groups/ListsNode.swift`, `Parity/Groups/ListsTable.swift` (changed).
  - `ui/swift/parity/DataTable.json`, `DataTable.cells.json`, `DataTable.sizes.json` and `DataTable.widths.json`,
    `ui/swift/Tests/NibtreeUITests/DataTableTests.swift`, `ui/web/src/native/adapters/DataTable.svelte`.
- Open questions:
  - `CommitGraph` has no twin yet (part 41): the story and the scenarios use a commit icon as the lead.
  - The web doc's list of column widths leaves out `side`'s 130 px, and its heights leave out `xsmall` and `xlarge`,
    which the type takes.
  - No scenario shows a scrolled table or a hovered row: `ImageRenderer` cannot draw a scroll view, and the web doc
    lists no states.
- For part 58, look first at:
  - The type inference of the four inits, above all the nil `lead` and `cell` where they are `EmptyView`.
  - `data-table-cells` and `data-table-cells-lead`: words of a named column sit on the baseline of the column's font,
    and each cell is clipped to its column.
  - `data-table-long-names`: where the ellipsis and the cut fall.
  - `data-table-fills`: the table takes the room above the last row.
  - By hand in the story: arrows, Return and a double click in the 5000 commits; a right click; "Show commit 2500"
    lands in the middle; the plain table loads 100 more near its end; the ref label's color on a selected row.
- CI: see the pull request; only the two frontend jobs run.
- PR: #234 (draft, into `feat/GM-146-swift-ui-library`).
