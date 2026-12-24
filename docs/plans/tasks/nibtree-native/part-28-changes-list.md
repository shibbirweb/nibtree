# Part 28: Changes list

## Goal

Changed files by repository and section, selected and staged, unstaged, discarded, ignored, with the menus. Replaces
the read-only list of part 4.

Features finished here: `gitignore`.

Features begun or continued, not finished: `changes` (until part 29).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-27.md`.
- What it must do, in `docs/wiki/`: `usage/Changes-and-Commits.md`, `developer/How-Changes-and-Commits-Work.md`,
  `usage/Ignoring-Files.md`, `developer/How-Ignoring-Files-Works.md`.
- `src/lib/views/ChangesView.svelte`, `src/lib/views/changes/RepoSection.svelte`, `sections.ts`,
  `selection.svelte.ts`, `mutations.ts`, `fileStatus.ts`.
- `src/lib/ignore/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `stage_files`, `unstage_files`, `discard_files`, `restore_discarded_lines`, `add_to_ignore`,
  `ensure_ignore_file`, `untrack_files`.
- Components it is made of: `NListRegion`, `NFileRow`, `NTree`, `NMenu`, `NStatusLetter`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the sections, the selection across repositories and the actions.
3. Build the list, as a tree and flat, with its menus and Undo after a discard.
4. Port the ignore actions. Extend the scene `changes-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SectionsTests`, `FileStatusTests`, `GitignoreTests`, `RepoSelectionTests` from the web tests; stage, unstage
  and discard on the messy demo, compared with `git status`.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A renamed file, a deleted one, a
  conflicted one; 3000 changed files; Selecting over two repositories; Names git quotes: é, tabs, quotes.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Stage and discard in two repositories.
- Do not tick README Status: the advisor does after the merge.
