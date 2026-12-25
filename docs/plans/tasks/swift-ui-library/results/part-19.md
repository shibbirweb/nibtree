# Part 19 results: TreeRow

- Done: `NTreeRow`, the Swift twin of the web `TreeRow`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props as the web: `row`, `icon`, `selected`, `focused`, `decoration`, `renaming`, `dropTarget`, `detail`,
  `customIcon`, `onclick`, `ondblclick` and `onrename`. Also its story, nine parity scenarios, `TreeRowTests` (11
  tests), the harness case and a web adapter (JSON cannot hold the snippets and handlers).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws all but `customIcon`, `detail` and the rename field. The tag uses `NTag`'s own font and box
    (`NTag.spec`, `NTagBox.draw`) in that canvas, so a tagged row costs no extra view.
  - `row` is `NTreeRowData<Node>`, for any `Node: NTreeNode`. `NTreeModel.rows` is the web's `treeRows`. `treeKey` is
    not ported: only Tree (part 20) uses it.
  - The state props default to off and `decoration` to nil; the web requires them all, as only Tree passes them.
  - `oncontextmenu` is the caller's `.contextMenu` and `onpointerdown` the caller's drag gesture. `onclick` reads
    `NSEvent.modifierFlags`, as in `NPaletteRow`.
  - The rename field is `NRenameField` with a tree row style (panel background, small radius). It selects a file's name
    up to its last dot. `onrename` runs once; the web's can run again when the field loses the focus.
  - While renaming, a double click does not reach `ondblclick`. On the web the event bubbles from the field.
  - The ignored mark keeps its `margin-left: auto` after a detail, so the two share the free room, as in the web CSS.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NTreeRow.swift`, `Layout/NTreeRowLook.swift`,
    `Layout/NTreeRowPaint.swift`, `Logic/NTreeModel.swift`, `Layout/NRenameFieldLook.swift` (new, moved out of
    `NRenameField.swift`); `Components/NRenameField.swift`, `NTag.swift` and `NFileIcon.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesTreeRow.swift`, `Parity/Groups/RowsTreeRow.swift` (new);
    `StoriesNavigationLists.swift`, `Parity/Groups/RowsNode.swift` (changed).
  - `ui/swift/parity/TreeRow.json`, `TreeRow.decorations.json`, `TreeRow.icons.json`, `TreeRow.long.json` and
    `TreeRow.marks.json`, `ui/swift/Tests/NibtreeUITests/TreeRowTests.swift`,
    `ui/web/src/native/adapters/TreeRow.svelte`.
- Open questions:
  - The web doc lists no states, so no scenario shows a hovered row or the strong selected color.
  - On the web, a detail and the ignored mark share the free room, so the detail stands mid-row. It looks unintended;
    the twin copies it (`tree-row-detail`). The advisor decides if the web CSS should change.
- For part 58, look first at:
  - The RenameField and Tag scenarios and tests: both files were refactored for this part.
  - `tree-row-rename`: only `release.notes` is selected, in light and dark.
  - `tree-row-marks`: the italic and the faded names, and the bold heading's letter spacing.
  - By hand in the story: a double click on a file renames it with its name selected up to the dot; tooltips change
    between the row and its badge.
- PR: #231 (draft, into `feat/GM-146-swift-ui-library`).
