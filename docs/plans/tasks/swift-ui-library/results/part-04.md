# Part 4 results: OptionList

- Done: `NOptionList`, the Swift twin of ui/web `OptionList`: groups with small-capital labels, one row per option
  drawn by an `option` builder, `optionKey`, the picked id as a `Binding<String?>`, `onPick`, keys from
  `NOptionMove` (port of `logic/optionMove.ts`), a scroll view only once the options overflow. Story, 3 parity
  scenarios, 6 tests, web parity adapter, chapter lines. On run 50180027586 (head 39dda8a3) the Swift UI CI passes
  for this part: build and tests pass, match passes, and all three OptionList scenarios are at 99.97% or better and
  faster than web. The only speed failure, `toolbar-rail-conflict`, is a Toolbar scenario this part did not touch.
  `bun run ui:swift:coverage` no longer lists OptionList (82 of 137, 55 left).
- Left: CI on the head that adds this file (see the last section); the advisor merges PR #208.
- Decisions:
  - D-04a (2026-12-18): while the options fit, `NOptionListRows` is the whole list: one layout and one canvas draw
    the box, group labels and row backgrounds around the option views. When its rows find they are taller than the
    box, it sets a flag (`NOptionListOverflow`, on the next main-queue turn) and the list becomes `NOptionListBox`
    around a `ScrollView`. It stays a scroll view after that, and its rows start over at that moment. Reason: speed.
    `ViewThatFits` (as `NPane` and `NStack` use) and a separate box frame and canvas cost about 40 ms per 200 lists,
    against the web's 21, and `option-list-first-picked` lost.
  - D-04b (2026-12-18): keyboard focus is read in the canvases from `context.environment.isFocused`, not
    `@FocusState`. Reason: no state per list; `.list:focus` only changes colors.
- Files: see below. The web adapter was not in the Code section. The web side needs it to pass `optionKey` and the
  `option` snippet, which JSON cannot hold (same pattern as the DescriptionList adapter).
- Open questions:
  - Speed noise is large on the shared runners. Web times for `option-list-first-picked` were 93, 96 and 130 ms
    across three runs, Swift 96, 102 and 100 ms. A later run can flap on it; the other two scenarios have margin.
  - Swift-UI-Library.md lists no twins. The "line for OptionList" went into "Props become presets" (builders for
    snippets) and Swift-UI-Parity.md (the `$name` template).
  - Unrelated speed failures seen (for `ci-baseline.md`, which part 1 had not written yet): `toolbar-top-bars`,
    `toolbar-rail-conflict`, `split-handle-dragging`, `fieldset-dim`, `zoom-bar-actual`. Each failed in one run
    only, by 1 to 15%.
- PR: #208 (draft, into `feat/GM-146-swift-ui-library`).

## Files

- `ui/swift/Sources/NibtreeUI/Components/NOptionList.swift` (new)
- `ui/swift/Sources/NibtreeUI/Layout/NOptionListLook.swift` (new: look, rows and box layouts, drawing, overflow)
- `ui/swift/Sources/NibtreeUI/Logic/NOptionMove.swift` (new)
- `ui/swift/Sources/NibtreeShowcase/Parity/Groups/ChromeNode.swift` (case `OptionList`; slot `option`, `$name`)
- `ui/swift/Sources/NibtreeShowcase/StoriesChrome.swift` (story, group Forms)
- `ui/swift/parity/OptionList.json` (scenarios `option-list-themes`, `option-list-none-picked`,
  `option-list-first-picked`)
- `ui/swift/Tests/NibtreeUITests/OptionListTests.swift` (suite `OptionListTests`, 6 tests)
- `ui/web/src/native/adapters/OptionList.svelte` (new)
- `docs/wiki/developer/Swift-UI-Library.md`, `docs/wiki/developer/Swift-UI-Parity.md` (one line each)

## CI lines

Run 50180027586, head 39dda8a3 (integration merged at b7c551c3; `origin/feat/GM-146-swift-ui-library` has not
moved since):

- Swift UI library (build, test): success (job 154789411613, re-run because GitHub dropped the first attempt for
  lack of macOS runners). Suite "OptionList" passed, 147 tests in 46 suites passed.
- Swift UI parity (match): success (job 154750168300)
  - `option-list-themes 99.98% (same spot 99.97%)`
  - `option-list-none-picked 100.00% (same spot 100.00%)`
  - `option-list-first-picked 100.00% (same spot 100.00%)`
- Swift UI parity (speed): failure only on `toolbar-rail-conflict 471.6 vs 470.0 ms` (not this part's; job
  154750168169)
  - `option-list-themes 126.3 / 225.0` ok
  - `option-list-none-picked 133.4 / 168.0` ok
  - `option-list-first-picked 100.1 / 130.0` ok
- Frontend (check + Vitest): success

Earlier runs: 50161251552 (head f07919ce) failed speed on `option-list-first-picked 96.0 / 93.0`;
50167248950 (head b7c551c3) failed it at `102.1 / 96.0`. Fixed by D-04a and D-04b.

## Last head

Run for the commit that adds this file: see PR #208's checks.
