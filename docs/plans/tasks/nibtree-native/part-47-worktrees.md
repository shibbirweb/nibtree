# Part 47: Worktrees

## Goal

The worktrees section, the switcher, New Worktree with its preparation, lock, remove and prune.

Features finished here: `worktrees`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-46.md`.
- What it must do, in `docs/wiki/`: `usage/Worktrees.md`, `developer/How-Worktrees-Work.md`.
- `src/lib/views/git/worktrees/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `list_worktrees`, `worktree_summaries`, `add_worktree`, `remove_worktree`, `lock_worktree`,
  `unlock_worktree`, `prune_worktrees`, `worktree_has_changes`, `worktree_default_base`, `prepare_worktree`.
- Components it is made of: `NTree`, `NPickList`, `NDialog`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the two models.
3. Build the section, the switcher and the dialog.
4. Add the scene `worktrees`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WorktreeModelTests`, `SwitcherModelTests` from the web tests; add, lock, remove on the messy demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A worktree whose folder is gone;
  Removing one with changes; A branch open in another worktree; The app is open inside the worktree that goes.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Make a worktree and open it in a new window.
- Do not tick README Status: the advisor does after the merge.
