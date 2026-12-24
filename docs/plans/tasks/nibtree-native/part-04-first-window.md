# Part 4: A window that opens a real repository

## Goal

File > Open Folder shows a real folder: its repositories, the branch and the changed files, read only, and it follows
changes on disk. This is the first app worth trying.

Features begun or continued, not finished: `workspaces` (until part 8).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-03.md`.
- `library-gaps.md`: G10.
- What it must do, in `docs/wiki/`: `usage/Workspaces.md`, `developer/How-Workspaces-Work.md`.
- `src/lib/views/Workspace.svelte`.
- `src/lib/views/Header.svelte`.
- `src/lib/views/ChangesView.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NListRegion` and the other list twins were never seen in a window: their pictures come from `ImageRenderer`, which
  cannot draw a scroll view.
- The window is 1400 x 880, at least 960 x 600, with the window buttons at 14, 23.5 (`src-tauri/tauri.conf.json`).
- Components it is made of: `NAppShell`, `NAppHeader`, `NActivityBar`, `NListRegion`, `NFileRow`, `NSectionTitle`,
  `NEmptyState`, `NStatusBar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 1).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Write `WorkspaceStore` in the kit, small: folders, repositories, statuses, the active repository, and the refresh
   after `repo-changed` and `workspace-changed`.
3. Compose the window: header with repository and branch, the Changes list by repository, the status bar. A folder can
   also be given on the command line.
4. Try the header in a real window: moving it, its double click, the window buttons' place (G10).
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WorkspaceStoreTests` on the messy demo: the repositories in the right order, the nested one its own, counts
  equal to `git status`, a file written on disk shows up.
- Tests: App test: the window's content is made for the messy demo without a crash, light and dark.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No repository in the folder; A
  repository in a merge, with no commits, and with a detached HEAD; A folder removed while it is open; Long names in
  the header and the list.
- Every job named under Known facts passes on the PR's last commit.
- G10: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Part 5 brings the pictures; until then job A's test must make the window with the messy demo, light and dark.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 1.
- Do not tick README Status: the advisor does after the merge.
