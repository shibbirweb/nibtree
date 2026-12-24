# Part 32: Staging from a diff

## Goal

Stage, unstage and revert a hunk or lines, the three-pane staging view, and undo after a revert.

Features finished here: `inline-diffs`, `aligned-diffs`, `staging-view`.

Features begun or continued, not finished: `diffs` (until part 56), `revert-change` (until part 36).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-31.md`.
- What it must do, in `docs/wiki/`: `usage/Diffs.md`, `developer/How-Diffs-Work.md`, `usage/Inline-Diffs.md`,
  `developer/How-the-Inline-Diff-Works.md`, `usage/Aligned-Diffs.md`, `developer/How-the-Aligned-Diff-Works.md`,
  `usage/Staging-View.md`, `developer/How-the-Staging-View-Works.md`, `usage/Revert-a-Change.md`,
  `developer/How-Reverting-a-Change-Works.md`.
- `src/lib/diff/diffActions.ts`, `lineSelection.ts`, `revertChange.ts`, `diffLineMenu.ts`, `ThreePaneDiff.svelte`,
  `threeWay.ts`.
- `src/lib/views/changes/stagingDiffs.svelte.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `apply_selected_lines`, `restore_discarded_lines`, `stage_content`.
- Components it is made of: `NDiffView`, `NMergeFrame`, `NMergeConnector`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the line selection and the three-way model.
3. Add the hunk buttons and menus to the diff.
4. Build the staging view, editable in the working tree. Add the scene `staging-view`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `LineSelectionTests`, `RevertChangeTests`, `ThreeWayTests`, `StagingDiffsTests` from the web tests; stage
  half of a hunk on the messy demo and compare the index with git.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Lines next to each other, one
  staged; A file with Windows line ends; The file changes on disk while a hunk is staged; The last line without a
  break.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Stage single lines, then commit them.
- Do not tick README Status: the advisor does after the merge.
