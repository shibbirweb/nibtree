# Part 43: Push, pull, update, merge, rebase, reset and rollback dialogs

## Goal

The Git menu's main dialogs with their options and warnings.

Features begun or continued, not finished: `git-dialogs` (until part 44).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-42.md`.
- What it must do, in `docs/wiki/`: `usage/Git-Dialogs.md`, `developer/How-the-Git-Dialogs-Work.md`.
- `src/lib/views/git/PushDialog.svelte`, `PullDialog.svelte`, `UpdateProjectDialog.svelte`, `MergeDialog.svelte`,
  `RebaseBranchDialog.svelte`, `ResetDialog.svelte`, `RollbackDialog.svelte`.
- `src/lib/views/git/gitOptions.ts`, `integrateOptions.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `push_with_options`, `pull_with_options`, `outgoing_commits`, `merge_with_options`,
  `rebase_with_options`, `rollback_files`.
- Components it is made of: `NDialog`, `NField`, `NSelect`, `NCheckbox`, `NDataTable`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the option rules.
3. Build the seven dialogs from one frame. Clean stop point: after push, pull and update.
4. Add the scenes `push-dialog` and `reset-dialog`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `GitOptionsTests`, `IntegrateOptionsTests` from the web tests; each dialog's command once on the messy demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Force push asks twice, with
  lease; Nothing to push; Hard reset names what is lost; A merge that stops on conflicts leads to part 39.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Each dialog once in a test repository.
- Do not tick README Status: the advisor does after the merge.
