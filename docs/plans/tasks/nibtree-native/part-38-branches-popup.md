# Part 38: Branches popup and comparing branches

## Goal

The header's popup for every repository, and the tab that compares two branches.

Features finished here: `branches-popup`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-37.md`.
- What it must do, in `docs/wiki/`: `usage/Branches-Popup.md`, `developer/How-the-Branches-Popup-Works.md`.
- `src/lib/views/git/BranchesPopup.svelte`, `branchPopup.ts`, `branchPopupActions.ts`, `BranchCompareTab.svelte`,
  `BranchTab.svelte`.
- `src/lib/stores/branchTabs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `compare_branches`, `compare_with_worktree`, `revisions_file_diff`.
- Components it is made of: `NPopover`, `NPickList`, `NMenu`, `NDataTable`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the popup's model and actions.
3. Build the popup and the two tabs.
4. Add the scenes `branches-popup` and `branch-compare`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `BranchPopupTests`, `BranchTabsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Several repositories with the
  same branch; No recent branches; Typing a name that does not exist offers to create it.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Switch branches with the keyboard only.
- Do not tick README Status: the advisor does after the merge.
