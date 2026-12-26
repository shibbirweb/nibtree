# Part 46: Interactive rebase

## Goal

The dialog that reorders, squashes, fixes up, edits, drops and rewords commits, merges kept or not.

Features finished here: `interactive-rebase`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-45.md`.
- What it must do, in `docs/wiki/`: `usage/Interactive-Rebase.md`, `developer/How-Interactive-Rebase-Works.md`.
- `src/lib/views/git/InteractiveRebaseDialog.svelte`, `rebaseModel.ts`, `rebaseStart.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `rebase_plan`, `rebase_plan_onto`, `interactive_rebase`.
- Components it is made of: `NReorderList`, `NDialog`, `NMenu`, `NTextArea`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the model.
3. Build the dialog with drag and keys.
4. Add the scene `interactive-rebase`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `RebaseModelTests` from the web tests; reorder, squash and drop on the messy demo, compared with `git log`.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The first commit; A rebase that
  stops on a conflict; Commits that are pushed; 100 commits.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Squash two commits.
- Do not tick README Status: the advisor does after the merge.
