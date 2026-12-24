# Part 8: Workspaces in full

## Goal

All of `repoStore` that is not tabs: several folders, nested repositories, the active one, workspace files, Initialize
Repository, scan again, busy state and refreshes after each action.

Features finished here: `workspaces`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-07.md`.
- What it must do, in `docs/wiki/`: `usage/Workspaces.md`, `developer/How-Workspaces-Work.md`.
- `src/lib/stores/repo.svelte.ts` (1970 lines; folders, repositories, `run`, `runOp`, refreshes).
- `src/lib/stores/workspacePaths.ts`, `refreshPlan.ts`, `openingProgress.ts`.
- `src/lib/views/repoPicker.ts`, `workspaceActions.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Tabs and the open panel use absolute paths, git commands paths inside the repository; the first try broke here
  ("Invalid path" for a file of another repository).
- `run` and `runOp` keep busy state, errors and refreshes in one place; the native store keeps the same two doors.
- Commands it uses: `init_repository`, `unwatch_workspace`, `read_workspace_file`, `write_workspace_file`.
- Components it is made of: `NLoadingOverlay`, `NPickList`, `NPopover`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the path rules first, with every case of their tests.
3. Port the workspace half of the store and its refresh plan; leave tabs to part 16.
4. Build the repository switcher and the opening progress.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WorkspacePathsTests`, `RefreshPlanTests`, `OpeningProgressTests`: the cases of the web tests.
- Tests: `WorkspaceTests` on the messy demo: two folders, the nested repository active, a repository made and removed
  on disk, a workspace file saved and opened again.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A repository inside another
  one's ignored folder; A folder that is only a subfolder of a repository; A second action while one runs; A folder
  with 50 repositories.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Open the messy demo and switch repositories.
- Do not tick README Status: the advisor does after the merge.
