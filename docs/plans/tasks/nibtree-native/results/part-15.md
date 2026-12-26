# Part 15 results: file operations and drag and drop

## Check list

"Kit" is a test of `native/Kit` (job K, Linux), "real core" one of them with the Rust core in a folder of its own or on a
copy of the messy demo, "Rust" one of `src-tauri` (job R). "Window" is a test with a real window in `native/App` (job A),
"library" one of `ui/swift` (job L) and "scene" a picture of both apps (jobs A, S and P). **Every line that says window,
library or scene waits for macOS** unless it is ticked: see "Not checked on macOS yet".

Names and new entries:

- [x] New File and New Folder ask for a name, create it in the folder or next to the file, with the folders on the way:
  kit, real core.
- [x] A new file is selected and opened, a new folder opens: kit.
- [x] Rename, with the name selected without its extension; the opened file, open folders, the selection and a cut
  follow: kit, real core.
- [x] A name that is taken, in another case too, or that no disk takes is explained while it is typed: kit, with every
  case of `nameRules.cases.json`.
- [ ] How the question looks with such a name: scene `files-rename`, not checked on macOS.

Cut, copy, paste, duplicate, the Trash:

- [x] A cut moves once, a copy pastes again, a paste goes into the folder or next to the file: kit, real core.
- [ ] Cut rows are faded: scene `files-cut`, not checked on macOS.
- [x] Escape drops a cut, and is left alone without one: kit.
- [x] Duplicate makes a copy beside each entry; what was made before one fails is shown: kit, real core.
- [x] The Trash asks, names what goes, says that a folder takes its content along, and selects the next row: kit.
- [x] A file really goes to the Trash: real core, one file with a name of its own, taken out again.
- [x] Copy Paths, Copy Path and Copy Relative Path: kit.

The menus:

- [x] What each menu holds: of a file, a folder, a repository, a workspace folder, a deleted file, several rows, and
  below the rows: kit.
- [x] A right click on one of several rows is for all of them, on another row for that one alone: kit.
- [x] Opening it, choosing an item, Finder and the clipboard: window.
- [ ] How they look: scenes `files-menu`, `files-menu-folder`, `files-menu-many`, not checked on macOS.
- [ ] The right click itself: by hand.

Drags:

- [x] A drop moves after a question that the setting turns off, with Option it copies without one: kit.
- [x] A folder into itself, and a drop where the rows are already: kit, real core.
- [x] The label of the drag shows over other panels (G12): library.
- [x] Files from Finder are copied into the folder, also from outside the workspace: kit, real core, Rust.
- [ ] The drags themselves, from the tree and from Finder, over the panel's edge and in a scrolled list: by hand.

Keys:

- [x] Which key means what, and what other held keys change: kit.
- [x] Edit > Cut, Copy and Paste reach the tree, and a text field while that has the keyboard: window.
- [ ] The keys on a real keyboard: by hand.

Edge cases:

- [x] A name that exists, in another case too: kit, real core.
- [x] Moving a folder into itself: kit, real core.
- [x] Two selected entries, one inside the other: kit, real core.
- [x] Trash of a folder with an unsaved file is refused: kit, with a played list of unsaved files. Real ones come with
  parts 16 and 17.
- [ ] A drop over the edge of the panel goes nowhere: by hand; the library tests a spot outside of the tree.
- [x] The same operation twice at once runs once: kit.
- [x] Nothing is written when the folder, the workspace or the window closes under a question: kit.
- [x] 3000 rows cut, moved and forgotten: kit.
- [x] Names in every script, emoji, quotes, a repository in a repository: real core, on a copy of the messy demo.
- [x] An operation ends with its rows right, though a refresh is on its way: kit.
- [x] After a write everything is read once, by the watcher or, without it, after a moment: kit.
- [x] A file that Finder wrote with "é" as two characters has its color, untracked and staged: real core on macOS, and
  the rule in the kit on Linux.
- [ ] A small window, light and dark: scenes, not checked on macOS.

Compared with the current app's source: the labels "New File...", "Move to Trash" and "Remove Folder from Workspace", and
the keys Cmd+D, F2 and Cmd+Backspace, are the same.

## Done

- Kit: `FileOps`, `FileNames`, `DropCheck`, `FilesMenu`, `PathIndex`, `FileClipboard`, `FilesHost`, `FilesStore`'s
  operations, names, menu and keys, `WorkspaceStore.filesWritten`, and the commands in `CoreClient+FileOps`.
- App: `FilesPanelMenu`, `FinderDrop`, drags and the Edit menu in `FilesPanel`.
- Library: the label of a drag goes up to the window (G12 closed), `NTreeControl.dragFromOutside(at:ids:)`.
- Core: the command `file_copy_in`, for files dropped from outside the workspace.
- Scenes `files-menu`, `files-menu-folder`, `files-menu-many`, `files-rename`, `files-cut`, and the steps `addFile`,
  `openFileMenu`, `chooseItem` and `typeText`.

## Differences from the current app

- Files from Finder that lie outside the workspace are copied. The current app refuses them ("is outside the
  workspace"), though its user page promises the copy.
- Edit > Cut, Copy and Paste, chosen with the mouse, act on the rows while the tree has the keyboard. There only the
  keys do.
- An operation asked for again while it runs is not run a second time.
- After a move, a copy or a Trash that fails half way, the folders are read again, so that what did happen shows.
- A drop from Finder is refused while a question is open.
- On a Mac a file whose accent Finder wrote as two characters is looked up a second time as git writes it. The current
  app compares by bytes only, so such a file would show no color there (read in its source, not tried).

## Left

- Off in the menus until their parts: Open to the Side (18), Add to .gitignore (28), Resolve Conflict (39), Open in
  Integrated Terminal (49), Show Local History, Show Recently Deleted, Select for Compare and Compare Selected (57).
  "Compare with Selected" is not listed, as nothing can be selected for it yet.
- `FilesHost.Tabs` is the seam for part 16: `unsaved`, `follow` and `close`. Until then only the opened file follows.
- `files_exist` belongs to restoring tabs (part 16).
- Dragging rows out to Finder (G36): `NTree`'s drag is a SwiftUI gesture, so it would need a rebuild.

## Decisions

- The clipboard is one for each window, as in the current app. A cut may only take files out of folders that its window
  has open, so another window could not finish it.
- `NRenameField` is not used: the current app renames in a question, not in the row.
- Edit > Cut, Copy and Paste have no target, so AppKit asks whoever has the keyboard. The tree answers through SwiftUI's
  `onCommand`, a text field by itself. The menu bar needed no change. Cmd+D and Cmd+Backspace belong to no menu item that
  is on, so they reach the tree as keys.
- `file_copy_in` is a command of its own, so that `file_copy` keeps refusing sources outside the workspace, which a Rust
  test asks for. The MCP tools do not have it.
- The menus' lines are made in the kit, so that Linux tests them; the app only draws them.

## By hand

- Drag files in both directions with Finder: in, from the desktop onto a folder, onto a file and onto the empty part; out
  is not possible yet (G36).
- Drag a row over the editor and back, near the lower edge of a long list, over a closed folder, with Option, and press
  Escape on the way.
- Cmd+X, Cmd+C, Cmd+V, Cmd+D, F2, Shift+F6, Cmd+Backspace, Delete and Escape in the tree; then Cmd+C and Cmd+V in the
  field of the Rename question.
- Right-click a row, one of several, a workspace folder and the empty part.
- Put a file into the Trash and take it back in Finder.
- Paste a large folder, and close the window meanwhile.

## Open questions

- For the owner: the current app cannot take files from Finder (above). Recommended: `explorerFinder.ts` calls
  `file_copy_in`, in a pull request of its own into `develop`.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51952060729 | `8c5a356d` | K | passed: 436 tests |
| 51952060729 | `8c5a356d` | S | passed, but the menu stood in the corner and the wrong row was cut: seen in the pictures, fixed |
| 51952060852 | `8c5a356d` | F | the page `Commands-App-and-Tools.md` had more than 1200 words, fixed |
| 51953008053 | `0ca837bc` | F, W | passed |
| 51953008019 | `0ca837bc` | K, R (Linux, Windows), S | passed; pictures of `files-menu` and `files-cut` looked at again |
| 51954527250 | `22c552fc` | F, W | passed |
| 51954528776 | `22c552fc` | K, R (Linux, Windows), S | passed |
| 51954528776 | `22c552fc` | A | on macOS the 437 kit tests passed, and the app and the library compiled; one line of `FilesCommandsTests` did not, fixed, so the window tests and scenes did not run |
| 51955462627 | `d09f1d2b` | F, W | passed |
| 51955462601 | `d09f1d2b` | K, R (Windows), S, L | passed; L on macOS with 769 tests, `TreeGhostTests` among them |
| 51955462601 | `d09f1d2b` | A | on macOS the 55 window tests passed; 1 of 437 kit tests failed: the first of the two failures below |
| 51955462601 | `d09f1d2b` | R (Linux) | the second failure below |
| 51957823195 | `98205987` | K | failed as it should: the test of the first failure, without its fix |

## Two failures after the first results

**A file in the Trash kept its row** (`RealFileOpsTests`, "a file goes to the Trash", on macOS, once; the run before it
passed). The file was gone, its row was not.

- Cause: each read of a folder has a number, and an answer was dropped as soon as a later read had begun, not only once
  that one had answered. So when the watcher asked for a refresh while an operation read its folder, the operation's
  answer was dropped and it went on with the old rows. After a copy it also selected rows that were not there yet.
- Proven on the played core: `FilesReadingOrderTests` holds both answers back, and failed before the fix for the Trash
  and for a copy. **Not proven** is that the Mac met just this order: the log only shows the row that was left.
- The other explanation, a folder's stamp that does not change, does not fit the code: `stat_version` takes the size, the
  inode and both times in nanoseconds. That was read, not tried.
- Fix: an answer is dropped only when a newer one shows already. So `load` returns with its own answer or a newer one,
  and waits for no other read, which could keep it forever. An "unchanged" answer leaves the stamp of what is held.
  Tests: three answers in four orders, and a panel that hides, a workspace that closes and a read that fails meanwhile.

**`mcp::tests::start_stop_and_the_mcp_file`**, Rust on Linux, once: "nothing listens once off". This part does not touch
that code, and the job passed three times before with the same `src-tauri`. The test connects to the port it has just
let go, and other tests start servers at the same time, so one of them probably got that port. **Not proven.**

## Not checked on macOS yet

Proven there: the kit but for the failure above, with `finderNames` and part 14's `links()`; the window tests, with Edit >
Cut, Copy and Paste reaching the tree; the label of a drag beside a panel that clips (G12). The run of the last commit
is queued. Only it can prove:

- The fix of the first failure on the real core.
- The five new scenes beside the current app's, light and dark (job P).
- The Rust tests on macOS (job RM), with the one of `file_copy_in`.
