# Part 4 results: OptionList

- Done: `NOptionList` written (component, look and layout, `NOptionMove` keys), story, 3 parity scenarios, tests,
  web parity adapter, chapter lines. First push (f07919ce) compiled; speed failed on `option-list-first-picked`
  (96.0 vs 93.0 ms). Second commit drops `ViewThatFits` (it builds the rows twice) for a scroll view made only
  once the rows overflow, and merges the integration branch (icon fix de62e736). Run 50167248950 (head b7c551c3)
  still slower on `option-list-first-picked` (102.1 vs 96.0 ms): the fixed cost per list was the problem
  (about 40 ms per 200 lists against the web's 21; per option Swift was cheaper). Third commit: while the list
  fits, one layout and one canvas draw the box, labels and row backgrounds (no box frame, no second canvas), and
  focus comes from `isFocused` in the environment instead of `@FocusState`.
- Left: wait for the Swift UI CI on the PR head and fix what this part broke.
- Decisions: the list scrolls by switching to a `ScrollView` once its rows report an overflow from layout
  (`NOptionListOverflow`), not with `ViewThatFits` as `NPane` and `NStack` do. Reason: speed; it stays a scroll
  view after that, and its rows start over at that moment. While it fits, the rows layout is the whole list (box
  included); `NOptionListBox` is used only around the scroll view.
- Files: see the list below.
- Open questions: none yet.
- PR: #208 (draft, into `feat/GM-146-swift-ui-library`).

## Files

- `ui/swift/Sources/NibtreeUI/Components/NOptionList.swift` (new)
- `ui/swift/Sources/NibtreeUI/Layout/NOptionListLook.swift` (new: look, rows and box layouts, drawing)
- `ui/swift/Sources/NibtreeUI/Logic/NOptionMove.swift` (new: port of `logic/optionMove.ts`)
- `ui/swift/Sources/NibtreeShowcase/Parity/Groups/ChromeNode.swift` (case `OptionList`)
- `ui/swift/Sources/NibtreeShowcase/StoriesChrome.swift` (story)
- `ui/swift/parity/OptionList.json` (3 scenarios)
- `ui/swift/Tests/NibtreeUITests/OptionListTests.swift` (suite `OptionListTests`)
- `ui/web/src/native/adapters/OptionList.svelte` (new, not in the Code section: the web side needs `optionKey` and
  the `option` snippet, which JSON cannot hold)
- `docs/wiki/developer/Swift-UI-Library.md`, `docs/wiki/developer/Swift-UI-Parity.md` (one line each)

## CI lines

Run 50161251552 (head f07919ce), job "Swift UI parity (speed)":

- `option-list-themes 152.3 / 215.0` ok
- `option-list-none-picked 142.5 / 151.0` ok
- `option-list-first-picked 96.0 / 93.0` FAIL (fixed in the next commit, to be checked)
- `toolbar-top-bars 518.9 ms vs web 514.0 ms` FAIL: not this part's (Toolbar untouched); for `ci-baseline.md`.

Run 50167248950 (head b7c551c3), job "Swift UI parity (speed)" 154705629183:

- `option-list-themes 142.1 / 205.0` ok
- `option-list-none-picked 145.8 / 146.0` ok (barely)
- `option-list-first-picked 102.1 / 96.0` FAIL
- Not this part's, failed in the same run: `split-handle-dragging 17.6 vs 17.0`, `fieldset-dim 60.7 vs 52.0`,
  `zoom-bar-actual 85.3 vs 80.0` (components untouched; `toolbar-top-bars` passed this time, so these flap).
