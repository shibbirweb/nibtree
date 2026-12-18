# Part 2 results: PaletteRow

- Done: `NPaletteRow` written (one canvas plus the `end` buttons), with its item type, story, parity scenarios,
  web adapter and tests. Not built locally (CI only). CI run 50161738894 on `b8a98187`: it compiled, and
  "Swift UI parity (speed)" and "Swift UI parity (match)" passed with every PaletteRow scenario at 99.88% or better
  and faster than web. "Swift UI library (build, test)" and "Frontend (check + Vitest)" were cancelled there: GitHub
  never gave them a macOS runner ("not acquired by Runner of type hosted", capacity), not this part's doing.
  Then merged `origin/feat/GM-146-swift-ui-library` (`de62e736`, the icon fix) and pushed; CI runs on that head.
- Left: CI on the PR's head commit (the merge); the Swift build and tests still have to pass there.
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
- PR: #210 (draft, into `feat/GM-146-swift-ui-library`).

## CI lines

From run 50161738894, job "Swift UI parity (match)" (154686266069) and "Swift UI parity (speed)" (154686265808):

| Scenario | Match (same spot) | Swift vs web |
|---|---|---|
| palette-row-story | 100.00% (100.00%) | 155.1 ms vs 363.0 ms |
| palette-row-files | 99.95% (99.88%) | 112.9 ms vs 284.0 ms |
| palette-row-symbols | 100.00% (100.00%) | 107.2 ms vs 206.0 ms |
| palette-row-narrow | 99.98% (99.96%) | 64.3 ms vs 137.0 ms |
