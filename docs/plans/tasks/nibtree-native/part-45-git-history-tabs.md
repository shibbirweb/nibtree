# Part 45: File and line history, reflog, bisect and undo

## Goal

The rest of the Git menu: history tabs, comparing with a revision, the reflog, bisect with its banner, and Undo of the
last git action.

Features finished here: `git-menu`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-44.md`.
- What it must do, in `docs/wiki/`: `usage/Git-Menu.md`, `developer/How-the-Git-Menu-Works.md`.
- `src/lib/views/git/FileHistoryTab.svelte`, `LineHistoryTab.svelte`, `ReflogTab.svelte`, `bisectActions.ts`,
  `BisectBanner.svelte`, `undoPlan.ts`, `undoActions.ts`, `lineHistoryRange.ts`.
- `src/lib/stores/gitTabs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `file_history`, `line_history`, `compare_with_revision`, `get_reflog`, `last_action`,
  `move_head_back`, `bisect_state`, `bisect_start`, `bisect_mark`, `bisect_reset`.
- Components it is made of: `NDataTable`, `NDiffView`, `NNotice`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the ranges, the undo plan and the bisect state.
3. Build the tabs. Clean stop point: after both history tabs and the compare.
4. Build the reflog, bisect and Undo; no Git menu item may be left waiting.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `LineHistoryRangeTests`, `ReflogViewTests`, `BisectBannerTests`, `UndoPlanTests`, `GitTabsTests`,
  `ChangesTabTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A file renamed twice; Lines that
  did not exist then; Undo of a pushed commit is refused or warned; Bisect in one of several repositories.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Undo a commit, a checkout and a deleted branch.
- Do not tick README Status: the advisor does after the merge.
