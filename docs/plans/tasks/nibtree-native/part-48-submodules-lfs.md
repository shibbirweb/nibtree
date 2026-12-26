# Part 48: Submodules and Git LFS

## Goal

Submodules shown, updated, added and removed; LFS files, tracking, transfer and prune.

Features finished here: `submodules`, `git-lfs`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-47.md`.
- What it must do, in `docs/wiki/`: `usage/Submodules.md`, `developer/How-Submodules-Work.md`, `usage/Git-LFS.md`,
  `developer/How-Git-LFS-Works.md`.
- `src/lib/views/git/submodules/`.
- `src/lib/views/git/lfs/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `list_submodules`, `init_submodules`, `update_submodules`, `sync_submodules`, `add_submodule`,
  `remove_submodule`, `lfs_status`, `lfs_track`, `lfs_untrack`, `lfs_transfer`, `lfs_prune`, `lfs_install`.
- Components it is made of: `NSidebarRow`, `NDialog`, `NNotice`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 5).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the two models.
3. Build the submodule rows and dialog, the LFS notes in diffs and its menu.
4. Go through the milestone's list in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SubmoduleModelTests`, `LfsModelTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A submodule that was never
  fetched; A submodule inside a submodule; Git LFS is not installed.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 5.
- Do not tick README Status: the advisor does after the merge.
