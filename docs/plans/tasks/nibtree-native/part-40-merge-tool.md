# Part 40: The merge tool

## Goal

The three panes with changes accepted from both sides, an editable result, undo, navigation and save.

Features begun or continued, not finished: `merge-tool` (until part 41).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-39.md`.
- What it must do, in `docs/wiki/`: `usage/Merge-Tool.md`, `developer/How-the-Merge-Tool-Works.md`.
- `src/lib/merge/model.ts`, `mergeSession.svelte.ts`, `MergeEditor.svelte`, `MergeView.svelte`, `mergeConfirm.ts`,
  `inline.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The merge itself is done in Rust (`src-tauri/src/merge/engine.rs`, checked against `git merge-file`); `model.ts`
  keeps the chunks while the result is edited.
- Commands it uses: `load_conflict`, `save_resolution`.
- Components it is made of: `NMergeView`, `NMergeFrame`, `NToolbar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the model with every case of its tests.
3. Build the tool over `NMergeView`, with one undo step for one accepted change.
4. Add the scene `merge-tool`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `MergeModelTests`, `MergeInlineTests`, `MergeConfirmTests` from the web tests; the result of the demo's
  conflicts equals the current app's, byte by byte.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Both sides changed the same
  line, or only white space; A conflict at the first and at the last line; Leaving with changes that are not saved; A
  4000-line file.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Resolve a real conflict from start to commit.
- Do not tick README Status: the advisor does after the merge.
