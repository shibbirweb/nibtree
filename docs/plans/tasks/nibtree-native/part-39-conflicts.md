# Part 39: Resolving conflicts

## Goal

The banner of a stopped merge or rebase, the Conflicts dialog, and Accept buttons in the editor.

Features finished here: `conflicts`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-38.md`.
- What it must do, in `docs/wiki/`: `usage/Resolving-Conflicts.md`, `developer/How-Conflict-Resolution-Works.md`.
- `src/lib/views/OpBanner.svelte`, `src/lib/merge/ConflictsDialog.svelte`.
- `src/lib/editor/conflictMarkers.ts`, `conflictDecorations.ts`.
- `src/lib/views/git/operationActions.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `list_conflicts`, `accept_side`, `continue_operation`, `abort_operation`, `skip_rebase_commit`.
- Components it is made of: `NNotice`, `NDialog`, `NTable`, `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the conflict markers.
3. Build the banner, the dialog and the buttons over each conflict.
4. Add the scenes `conflicts-dialog` and `conflict-inline`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `ConflictMarkersTests` from the web tests; every kind of conflict of `make-conflict-repo.sh`, in a merge and
  with `--rebase`.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Deleted on one side, both added,
  binary; A conflict in a nested repository; Markers left in the file; Continue with a hook that fails.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Finish and abort a merge.
- Do not tick README Status: the advisor does after the merge.
