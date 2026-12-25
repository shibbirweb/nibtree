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

Read 2026-12-26 at part 7's end. Names are fixed; what is inside may change when the compiler says so.

- **First: the core that once stood still.** Run 51824300748 (part 6) hung in the kit's tests on macOS from their first
  tenth of a second; part 7's run 51832739423 passed the same step in 86 seconds. So it comes and goes, and the app
  starts the core the same way. Find it before anything else, with a workflow file of its own that only this branch has
  (`on: push` to this branch, for that file's path; a draft does not hold it back): build the kit's tests once on macOS,
  run them up to 40 times, each with a limit of 60 seconds, and at the first that hangs print the stacks of all its
  threads (`sample`) and stop. Then fix the cause, in the tests or in the core, run the loop once more to show it, and
  delete the file. Never call a limit, a retry or fewer threads a fix. If 40 runs pass twice, write that down, keep part
  7's stacks after five minutes and go on.
- Also try the start of the core itself in that loop: the packed app's `--check`, 20 times, if the job has it cheaply.
- `WorkspaceStore` grows in extensions, no file over 300 lines: `+Folders` (open several, `addFolder`, `removeFolder`,
  `closeWorkspace`), `+File` (`openWorkspaceFile`, `saveWorkspaceAs`, keeping a linked file in step), `+Running`
  (`run`, `runOp`). `WorkspaceFolder` gets `repositoryRoots`, as a scan compares them folder by folder.
- Pure in `Rules/`: `WorkspacePaths.swift` (all of `workspacePaths.ts` with its tests: `folderFor`, `locateAbsolute`,
  `relativeTo`, `joinPath`, the workspace's id and name, `unionRepositories`) and what `FilePath` has already stays the
  one place for it. The id must be the one the current app makes, as `state.json` is keyed by it.
- `WindowOpener` opens all folders of a saved window and a workspace file with its missing folders told, and writes
  `lastSession`, `lastSessionFile`, `activeRepos`, `recentFolders`, `recentWorkspaces` and `recentWorkspaceFiles` as
  `rememberSession`, `rememberActiveRepo` and `addRecent` do, 12 at most.
- **A window nobody has.** When the core answers late at the start, the app goes on with one window, but the book holds
  every restored one, and opening one of their folders brings a window to the front that does not exist: nothing
  happens. `WindowController.focus` says whether it found one; if not, the folder opens where it was asked for. Test it.
- `run` is the only door for what changes a repository: busy label, one refresh after it also when it failed, the error
  told. The web lets a second action start while one runs and shows the last label; look at what its buttons do (`busy`
  in `Header.svelte` and the dialogs disable them) and do the same, no queue. `runOp` tells of conflicts and makes the
  repository active; the Conflicts list itself is part 39.
- Refreshes: `RefreshPlan` has the rules since part 4. Add what a write needs (`treeChanged`, `refreshRepo` with or
  without refs) and keep the rule that an older answer never replaces a newer one, with tests that answer out of order.
- Toasts come in part 12. Until then errors go to the banner of part 4, and what only informs or succeeds goes into one
  function of the store that says nothing yet, with the web's words, so that part 12 has one place to connect.
- Header: the folder and repository buttons get their menus from `Header.svelte` (`workspaceMenu`, `repoPickerMenu`):
  the same labels, order, check mark and hints, as data from a pure function in the kit, tested there, shown with
  `NMenuButton`. The branch menu is part 30, recent entries part 13: leave their lines out and say so in the scenes'
  `missing`. The repository button shows only when `showRepoPicker` says so.
- File menu: Open Workspace from File..., Add Folder to Workspace..., Save Workspace As..., Close Folder, in the order
  of `menuSpec.ts`. The workspace suffixes are in `workspacePaths.ts` and `workspace_file.rs`.
- The empty Changes panel of a folder without git gets Initialize Repository (`NoRepository.svelte`), where
  the web has it.
- Scenes: `repository-menu` (the menu open; if a picture of its own window cannot hold it, draw its content in the
  window and say so), `two-folders` (a workspace of two demo folders, the nested repository active), `opening-folder` if
  it can be held still. Take from `missing` in the older scenes what now exists.
- 50 repositories: make them in the test, count the reads at once (4) and check that the list is complete.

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
