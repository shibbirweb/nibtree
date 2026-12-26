# Part 15: File operations and drag and drop

## Goal

New file and folder, rename, copy, cut, paste, duplicate, move by drag, trash, drops from Finder, and the panel's
context menu.

Features finished here: `file-operations`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-14.md`.
- `library-gaps.md`: G12.
- What it must do, in `docs/wiki/`: `usage/File-Operations.md`, `developer/How-File-Operations-Work.md`.
- `src/lib/views/files/explorerOps.ts`, `explorerMenu.ts`, `fileOps.ts`, `fileNames.ts`, `dragDrop.ts`,
  `fileClipboard.svelte.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `file_create`, `file_rename`, `file_copy`, `file_move`, `file_trash`, `files_exist`.
- Components it is made of: `NTree`, `NMenu`, `NDialog`, `NRenameField`, `NDragGhost`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-26 while part 14 ended. Names are fixed; what is inside may change when the compiler says so.

- First, a check left by part 14: Finder may write "é" as two characters and git, with `core.precomposeunicode`, tells
  it as one. Rows find their color by bytes (`PathKey`), so such a file may show none, and moves and the clipboard may
  miss it. A test on the real core on macOS: a file written decomposed, untracked, then staged. If the color is
  missing, look it up a second time by the composed spelling when no byte-equal entry is there; two files that differ
  only in that must keep their own colors. The current app compares by bytes too: write down what it does.
- Kit, `Rules/`: `FileOps` (`fileOps.ts`: groups, labels, targets, keys), `FileNames` (`fileNames.ts`; its tests read
  `nameRules.cases.json`, as the Rust side does), `DropCheck` (`dragDrop.ts`; `dropPointToCss` is not needed). Moves,
  `forget`, `TreeSelection.all`, `following`, `rowAfterRemoval`, `topLevel` and `RevealWords` are there from part 14.
- Kit, `CoreClient+Files`: `fileCreate`, `fileRename`, `fileCopy`, `fileMove`, `fileMoveClash` (`file_move` with
  `dryRun`: it answers a name or null, not moves) and `fileTrash`. `files_exist` is for restoring tabs: part 16.
- Kit, `Stores/FileClipboard`: paths and a mode, one for the app, so a copy in one window can be pasted in another;
  the current app has one for each window: say so as a difference, or keep one for each window if a cut would then
  move files out of a workspace that the other window does not hold. It is not the clipboard of macOS, as in the
  current app.
- Kit, `Stores/FilesStore+Operations`: `explorerOps.ts` and `explorerNames.ts`, in the same order of steps, with the
  same words. Questions go through `WindowDialogs` and messages through `workspace.tell`.
  - What is asked twice while the first one runs must not run twice: two presses of Cmd+V, or Return on a question.
  - A window or folder that closes while a question is open: nothing is written after it.
  - After a write: read the touched folders at once, then `RefreshPlan.writeFallback` after `watcherFallback`
    (`repo.svelte.ts`, `filesWritten` and `afterWatcher`). Status and listing are read once, not twice.
  - `checkUnsaved`, `retargetTabs` and `closeTabsUnder` need tabs. Put one seam in for part 16, as `openFile` is;
    until then the opened file follows a move and is forgotten when it goes to the Trash.
  - A failure half way: `duplicate` keeps what was made and tells the rest. Show what did happen.
- **Tests never touch the owner's or the runner's real files:** every write in a folder that the test made.
  `file_trash` moves to the real Trash: call it once on a file with a unique name in the real core test, and take that
  one file out again; everything else uses the fake core. No clicks or keys are posted to the system.
- App, `FilesMenu`: `explorerMenu.ts` through `chrome.openContextMenu`, for a row, for several and for the space
  below. A right click on a row that is not selected selects it alone. The hints come from `FileOps`, in the app's way
  to write keys. `SystemActions` has Finder and the clipboard.
  - Items whose feature comes later stand in the menu and are off, each named in `missing` and in the results: Show
    Local History, Show Recently Deleted and the Compare items (57), Resolve Conflict (39), Add to .gitignore (28,
    look there), Open in Integrated Terminal (49), Open to the Side (18). Initialize Repository, Set as Active, Add
    and Remove Folder work now if the store has them.
- Keys: in the tree's `onkeydown`: Cmd+X, C, V, D, F2, Shift+F6, Cmd+Backspace, Delete, and Escape, which only drops a
  cut. The Edit menu's Cut, Copy and Paste have the same keys and AppKit asks the menu first: they must reach the tree
  while it has the keyboard, and a text field while that has it. Say in the results how this was solved, and test it
  in a window by asking the menu item, not by posting an event.
- Drag inside the tree: `draggable`, `dropRoot` with one workspace folder, `canDrag` false for deleted rows and
  workspace folders. Option copies. The question "Move" follows `confirmDragAndDrop`.
- Finder: the current app takes drops from Finder and gives none. The review line says "both directions": dragging out
  is an addition. Do it only if `NTree`'s own drag allows it without a rebuild; else write it into `library-gaps.md`.
  - In: `NTreeControl.dragFromOutside`, `endOutsideDrag`, `cancelOutsideDrag`. The welcome screen's drop of folders
    (part 13) must keep working, and a drop beside the panel does what the current app does with it: nothing.
- G12, the ghost cut off by the panel: `zIndex` cannot leave a panel that clips. Draw it in the window's own layer,
  over the panels, as menus and toasts are; the same for a drag from a scrolled list. Close the gap or say what is
  left.
- Rename and new entries use the prompt, as in the current app, not `NRenameField` in the row: the plan names that
  component, but the current app's `Tree` gets no `onrename` here.
- Scenes, both apps: `files-menu` (a file's menu), `files-menu-folder`, `files-menu-many`, `files-rename` (the prompt
  with a name that is taken) and `files-cut` (faded rows). They need a step that opens the menu of a row in both apps.
- Speed: Cmd+A does not exist here; but 3000 rows selected with Shift and then cut must not hang. Look at `topLevel`
  and at what is looked up for each row.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port names, operations and the drop rules.
3. Close G12, then drag inside the panel, from Finder and to Finder.
4. Build the context menu, with items of later parts disabled.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `FileNamesTests`, `FileOpsTests`, `DragDropTests` from the web tests; each command once on the messy demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A name that exists, in another
  case too; Moving a folder into itself; Trash of a folder with an unsaved file; Two selected entries, one inside the
  other; A drop over the edge of the panel.
- Every job named under Known facts passes on the PR's last commit.
- G12: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Drag files in both directions with Finder.
- Do not tick README Status: the advisor does after the merge.
