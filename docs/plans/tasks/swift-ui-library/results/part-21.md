# Part 21 results: Table

- Done: `NTable`, the Swift twin of the web `Table`, written but **not compiled**: no Swift job runs before part 58
  (D13). Every prop of the web component, with the same names and defaults (`rowKey`, `onSelect`, `onOpen`, `cell`).
  Also `NDataColumn` and `NDataColumnWidth` (`logic/table.ts`), its story, seven parity scenarios, `TableTests`
  (8 tests), the harness case and a web adapter (JSON cannot hold the `cell` snippet).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the box, the header and the rows' colors, under one flat layout of all the cells. Only that canvas
    watches the pointer's row, so hovering does not draw the cells again.
  - It gets a scroll view (both ways) once the rows or the named columns do not fit. Its header is then a canvas of its
    own that stays at the top, and the rows' colors are drawn 200 rows to a canvas.
  - The selection rules are `NRowPick`, which the lists use. A double click selects, then calls `onOpen`.
  - Without a binding, `selected` and `selection` stay empty, as in `NList`; the web keeps them itself.
  - The web table is a tab stop that no key works, so the Swift one takes no keyboard focus.
  - A click on a control in a cell is the control's only; on the web it also selects the row.
  - In a table scrolled sideways the rows' colors and the header cover all columns; on the web they end at the box's
    width.
  - `cellText` of `logic/table.ts` is not ported: only DataTable (part 22) uses it. `NDataColumn` already has the
    `tone`, `mono` and `small` that DataTable reads.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NTable.swift`, `Layout/NTableLook.swift`,
    `Layout/NTableLayout.swift` and `Logic/NTableColumns.swift` (new).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesTable.swift`, `Parity/Groups/ListsTable.swift` (new);
    `StoriesNavigationLists.swift`, `Parity/Groups/ListsNode.swift` (changed).
  - `ui/swift/parity/Table.json` and `Table.cells.json`, `ui/swift/Tests/NibtreeUITests/TableTests.swift`,
    `ui/web/src/native/adapters/Table.svelte`.
- Open questions:
  - No scenario shows a hovered row or a scrolled table: the web doc lists no states, and `ImageRenderer` cannot draw a
    scroll view.
- For part 58, look first at:
  - `NOptionListLook.draw` (part 4): `let fill` and then `guard let fill` in the same scope may not compile. `NTable`
    avoids it.
  - `table-long-names`: the header "Last changed by" wraps to two lines, a little taller than its row, and starts at
    the row's top.
  - `table-fills`: the box takes the room above the last block.
  - By hand in the story: scroll the 30 files and click a row just under the header; the row hidden behind the header
    must not light up or be picked. Cmd and Shift click in the second table.
- PR: #233 (draft, into `feat/GM-146-swift-ui-library`).
