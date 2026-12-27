# Part 42: Stashes and shelf

## Goal

Stash and shelve changes, look at them, and bring them back.

Features finished here: `stashes`, `shelf`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-41.md`.
- What it must do, in `docs/wiki/`: `usage/Stashes.md`, `developer/How-Stashes-Work.md`, `usage/Shelf.md`,
  `developer/How-the-Shelf-Works.md`.
- `src/lib/shelf/`.
- `src/lib/views/sidebar/actions.ts` (stashes).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `get_stashes`, `stash_push`, `stash_apply`, `stash_drop`, `stash_clear`, `shelve_changes`,
  `list_shelf`, `unshelve`, `shelf_file_diff`, `rename_shelf`, `delete_shelf`.
- Components it is made of: `NTree`, `NDialog`, `NDiffView`, `NCheckbox`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the shelf model.
3. Build the stash rows, the shelf panel and the shelve dialog.
4. Add the scene `shelf-panel`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add `shelf` to the panels of the MCP tool `show_panel`.

## Done when

- Tests: `ShelfModelTests` from the web tests; stash and shelve on the messy demo and back, with the same files after.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Untracked and binary files; A
  stash that conflicts when applied; The shelf of a repository that is gone.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Shelve part of the changes and bring them back.
- Do not tick README Status: the advisor does after the merge.
