# Part 2 results: PaletteRow

- Done: `NPaletteRow` written (one canvas plus the `end` buttons), with its item type, story, parity scenarios,
  web adapter and tests. Not built locally (CI only). CI: waiting for the first run.
- Left: CI on the PR's head commit; fix what it reports.
- Decisions: none new.
- Files:
  - `ui/swift/Sources/NibtreeUI/Components/NPaletteRow.swift`: the view and its frame (`Layout`).
  - `ui/swift/Sources/NibtreeUI/Logic/NPaletteItem.swift`: the Swift side of `logic/palette.ts` `PaletteItem`
    (added to the Code section's list: the row's `item` prop needs a type).
  - `ui/swift/Sources/NibtreeUI/Layout/NPaletteRowLook.swift`: the parts and the CSS flex math.
  - `ui/swift/Sources/NibtreeUI/Layout/NPaletteRowPaint.swift`: the drawing.
  - `ui/swift/Sources/NibtreeUI/Layout/NPaletteRich.swift`: the title and folder lines (dim category, bold
    accent matches, ellipsis).
  - `ui/swift/Sources/NibtreeShowcase/Parity/Groups/RowsNode.swift`: the `PaletteRow` case and `paletteItem`.
  - `ui/swift/Sources/NibtreeShowcase/StoriesChrome.swift`: the story (the web story's seven rows).
  - `ui/swift/parity/PaletteRow.json`: scenarios `palette-row-story`, `palette-row-files`,
    `palette-row-symbols`, `palette-row-narrow`.
  - `ui/web/src/native/adapters/PaletteRow.svelte`: turns a scenario's file icon name into a view (added to the
    Code section's list, as FileRow has one).
  - `ui/swift/Tests/NibtreeUITests/PaletteRowTests.swift`: suite `PaletteRowTests`.
  - `docs/wiki/developer/Swift-UI-Library.md`: the chapter has no list of twins, so one sentence on props typed by a
    `logic/` module (`NPaletteItem`) and `onPick`.
- Drift from Base: `ci-baseline.md` does not exist yet (part 1 not finished when this part started), so speed
  failures are judged against the integration branch's own CI.
- Open questions: none.
- PR: to be opened.

## CI lines

To be filled from the run log.
