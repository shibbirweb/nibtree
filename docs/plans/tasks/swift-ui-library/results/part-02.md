# Part 2 results: PaletteRow

- Done: `NPaletteRow` written (one canvas plus the `end` buttons), with its item type, story, parity scenarios,
  web adapter and tests. Not built locally (CI only). CI run 50161738894 on `b8a98187`: it compiled, and
  "Swift UI parity (speed)" and "Swift UI parity (match)" passed with every PaletteRow scenario at 99.88% or better
  and faster than web. "Swift UI library (build, test)" and "Frontend (check + Vitest)" were cancelled there: GitHub
  never gave them a macOS runner ("not acquired by Runner of type hosted", capacity), not this part's doing.
  Then merged `origin/feat/GM-146-swift-ui-library` (`de62e736`, the icon fix). CI run 50189320855 on `4e1eef76`:
  "Swift UI library (build, test)" and "Swift UI parity (match)" passed, PaletteRow's speed scenarios passed again;
  "Frontend (check + Vitest)" failed on the wiki check (this part's sentence made `Swift-UI-Library.md` 1203 words,
  over 1200), fixed by shortening it; the wiki check passes locally.
- Speed failures this part did not cause (run 50189320855, job 154782240396), in components it does not touch, all
  passing in run 50161738894 a few hours earlier, so runner noise: `toolbar-boxed-bars` 572.9 ms vs web 419.0,
  `fieldset-dim` 43.0 vs 39.0, `zoom-bar-actual` 95.7 vs 92.0, `toolbar-rail-conflict` 426.2 vs 420.0.
- CI run 50197673882 on `46d8efda` (the wiki fix): every job passed but "Swift UI parity (speed)" (job
  154810756871), where PaletteRow's four scenarios passed and two others failed: `fieldset-dim` 49.6 vs 40.0 (in
  `ci-baseline.md`) and `zoom-bar-actual` 85.5 vs 77.0 (NZoomBar, not in the baseline, not touched here; it passed
  in run 50161738894 and in the baseline run, so runner noise).
- Then merged `origin/feat/GM-146-swift-ui-library` again (`5803fc23`, part 1's `ci-baseline.md`). CI run
  50206411973 on `e929733e`: Swift UI library (build, test), Swift UI parity (match), Frontend and every Rust job
  passed; PaletteRow's speed scenarios passed. "Swift UI parity (speed)" (job 154839867146) failed only on
  scenarios of components this part does not touch: `fieldset-dim` 44.5 vs 39.0 (baseline), `status-item-slots`
  80.4 vs 78.0, `zoom-bar-fitted` 81.9 vs 73.0, `toolbar-rail-conflict` 384.3 vs 373.0. Which ones fail changes
  from run to run (`toolbar-boxed-bars` and `zoom-bar-actual` before, passing now), all within a few ms of web:
  runner noise, for the advisor to re-run or add to the baseline.
- Left: nothing in PaletteRow. Open for the advisor: the noisy speed scenarios above.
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
- Drift from Base: `ci-baseline.md` did not exist when this part started; part 1 added it later (`5803fc23`,
  merged in), and speed failures are judged against it.
- Open questions: should near-tie speed scenarios of untouched components (listed above) go into
  `ci-baseline.md`? They make the speed job fail on most runs.
- PR: #210 (draft, into `feat/GM-146-swift-ui-library`).

## CI lines

First seen in run 50161738894 (jobs 154686266069 match, 154686265808 speed). On the PR head `e929733e` (run
50206411973, jobs 154839867421 match, 154839867146 speed) the match figures are the same and speed is story 123.3 vs
340.0, files 110.0 vs 220.0, symbols 92.8 vs 237.0, narrow 66.4 vs 148.0 ms.

| Scenario | Match (same spot) | Swift vs web |
|---|---|---|
| palette-row-story | 100.00% (100.00%) | 155.1 ms vs 363.0 ms |
| palette-row-files | 99.95% (99.88%) | 112.9 ms vs 284.0 ms |
| palette-row-symbols | 100.00% (100.00%) | 107.2 ms vs 206.0 ms |
| palette-row-narrow | 99.98% (99.96%) | 64.3 ms vs 137.0 ms |
