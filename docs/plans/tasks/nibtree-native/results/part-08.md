# Part 8 results: workspaces in full

## Check list

"Rule" is a kit test of a pure rule, "fake" one against a core the test plays, "real" one on the Rust core, "messy"
one on the messy demo too (all in job K, on Linux). "Window" is a test in job A and "library" one in job L: both run on
macOS only, and this part did not wait for them. "Scenes" are the current app's pictures (job S).

- [x] Every case of `workspacePaths.test.ts` but the Windows ones, and two spellings of an accent: rule.
- [x] The cases of `refreshPlan.test.ts` and `openingProgress.test.ts`, and the words of the card: rule.
- [x] Two folders, the nested repository active, saved to a file and opened again, with its active repository: messy.
- [x] A repository made and removed on disk: real, since part 4. What a scan finds by itself is noted: fake.
- [x] Add a folder, add it again, take out each one until the workspace closes: fake.
- [x] A repository around two folders stays while one of them does: fake.
- [x] A workspace file with comments, a missing folder, no folder at all, a full disk: fake, real.
- [x] Folders added or taken out are written into the linked file: fake.
- [x] Initialize Repository in a plain folder, and in one that is gone: real.
- [x] A repository inside another one's ignored folder: real.
- [x] A folder that is only a subfolder of a repository: messy.
- [x] A second action while one runs: fake. Both run, and the last label shows.
- [x] An action that fails: told, and its repository is read once all the same: fake.
- [x] 50 repositories: four reads at once and a complete list: fake; opened for real too: real.
- [x] Answers out of order: two scans, a folder added during a scan, two openings: fake.
- [x] A window that comes back opens all of its folders, or its workspace file: fake, real.
- [x] A folder of a window that nobody has opens where it was asked for: fake. In a new window: window, passed in job A.
- [x] The lines of both header menus, their order, hints and check mark, and when the repository's shows: rule. Compared
  with the current app's pictures `repository-menu` and `workspace-menu`: scenes, looked at.
- [ ] The menus on the screen, opened with the mouse, the arrow keys and Escape: not checked, by hand.
- [x] The native pictures `repository-menu`, `workspace-menu` and `two-folders` beside the current app's: job P, match
  94.7 to 98.3%; `repository-menu` looked at. A path too long for the menu stays on one line here; there it wraps.
- [x] The File menu's four new items, and that three of them are off without a folder: window.
- [ ] The four dialogs of macOS (open, add, open a workspace file, save as): not checked, by hand.
- [ ] The card while a big folder opens, and its hint after four seconds: not checked. No scene can hold it still, as
  the current app's core always answers. `NLoadingOverlay` itself is matched in the library.
- [ ] The header's picker is as large as the ghost button of the library: library.

## The kit's tests that stood still on macOS

**The core never stood still. One test waited without an end.**

- A workflow of its own ran the tests again and again. Run 51834030753 hung in its 21st of 40, and printed the stacks:
  no thread was blocked, neither in Rust nor in Swift. The main thread and all others were idle. The app's `--check`
  started the core 20 times without a hang.
- The log of part 6 misled: into a pipe the tests write in blocks, so the last lines are lost when it is ended. "58 of
  120 tests passed, then nothing" was only what had been written until then. This log ended inside a word too.
- What waited: `changesMeanwhile` in `WorkspaceStoreOrderTests` slept 100 ms and took it that five events had arrived.
  On a busy machine one came later and asked for a third read, which the test never answered. Nothing ends such a wait:
  neither the test's time limit nor cancelling.
- The fix: the test waits for an event sent after the five, and afterwards answers everything. A read too many is a
  failure now. No limit and no retry.
- **Proven** (read in part 9): run 51835137679 hung in its third run of part 7's code and named this test, "changes
  while a status is read cause one more read after it...". With the fix, 40 runs passed.
- The workflow file is deleted. It is in `cd6df96d`, for the next time.

## Done

- `native/Kit/Sources/NibtreeKit/Rules/`: `WorkspacePaths`, `OpenWorkspace` (id, name, file names, all repositories
  once) and `HeaderMenus` (the lines as data).
- `WorkspaceStore`: `+Folders` (`open(folderPaths:)`, `addFolder`, `removeFolder`, `closeWorkspace`), `+File`
  (`openWorkspaceFile`, `saveWorkspaceAs`), `+Running` (`run`, `runOp`, `refreshRepository`, `initializeRepository`).
- `run(_:in:refresh:failure:success:_:)` is the door for parts 15, 28 to 48. `busy` is the label for the header, and
  what turns buttons off.
- `tell(_:)` and `onNote` in `WorkspaceNote.swift`: what only informs or succeeded. Part 12 connects its toasts there.
- `treeVersions` counts what Git LFS follows (part 48).
- `WindowOpener` writes the session, the recent folders, workspaces and files, and the active repositories, but not
  before the settings are read: a list written earlier would replace the one in the file.
- `NMenuButton` in the library has a second form: a header's picker, with views for its words, a count and `isOpen`.
  Part 30 uses it for the branch.
- Scene steps `openFolders`, `activate` and `openMenu`. Every native scene starts with an empty `state.json`.

## Differences from the current app

- Of two actions at once, the label of the first is back when the second ends. There, the first one to end clears it,
  and buttons are on again while the other still runs.
- A header menu opens under its button; there, at the pointer.
- All names in the repository's menu are indented for the check mark; there, only the active one's.
- Missing folders of a workspace file are in the banner, as an error is, until there are toasts.
- When the last session's workspace file is gone, its folders open as there, and the banner stays.
- A folder that is added while another workspace opens is dropped; there, it goes into the new one.
- File > Add Folder, Save Workspace As and Close Folder are grey without a folder; there, they do nothing.

## Left

- Recent folders in the workspace's menu (part 13); the branch's menu (30); git's progress in the header (30); the
  conflicts list that `runOp` opens (39); the summary of git's output in its message (30, with `gitReport.ts`).
- Read `readEverything` again for the tabs: `closeWorkspace` and `removeFolder` ask nobody yet (parts 16 and 17).
- G30: `NStack` cannot wrap, so the two buttons of an empty Changes panel are cut in a narrow one (part 10).
- Job L of this part: it was dropped, as no macOS runner took it, and was started again in part 9 (run 51837274355).

## Decisions

- The store asks `mayOpen` before it opens, so that one place counts openings, for a folder and a workspace file alike.
- The four `didChange...` hooks of the store belong to `WindowOpener`; screens use `onNote` only.

## Files

`native/Kit/Sources/NibtreeKit/{Rules,Stores,Settings}/`, `native/App/Sources/NibtreeScreens/`, `native/scenes/`,
`native/scripts/pictures/`, `ui/swift/Sources/NibtreeUI/Components/NMenuButton.swift`.

## By hand

- Open the messy demo and switch repositories in the header: the branch, the status bar and the blue mark follow.
- Quit and start again: the same repository is the active one.
- Add `libs`, save the workspace, close it, and open the file with File > Open Workspace from File...
- Open the menu of the workspace's name and use the arrow keys, Return and Escape.
- Open your home folder or another big one: the card shows, and after four seconds its hint.

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51834030753 | `native-core-hang.yml` | macOS | hung in run 21 of 40, as wanted; `--check` 20 times: passed |
| 51835137679 | `cd6df96d` | macOS | passed: hung without the fix, 40 times well with it |
| 51837274355 | last commit | A, P | passed: 196 kit tests, 15 app tests, the pictures |
| 51835867567 | first push of the code, draft | K, S | passed: 195 kit tests, 22 pictures of the current app |
| 51835867616 | first push of the code, draft | F, W | passed |

The runs of the last commit, and macOS, are on pull request 281.
