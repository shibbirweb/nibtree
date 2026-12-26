# Part 14 results: the Files panel and file icons

## Check list

"Kit" is a test of `native/Kit` (job K, Linux), "real core" one of them with the Rust core on the messy demo or in a
folder of its own. "Window" is a test with a real window in `native/App` (job A), "library" one of `ui/swift` (job L)
and "scene" a picture of both apps (job P), looked at beside the current app's.

The tree:

- [x] One folder shows what is in it, several a row for each; an empty folder says so: kit.
- [x] Folders first, then by name; deleted files stand where they were, by the same order: kit, real core.
- [x] A folder is read when it opens, and what was below it goes when it closes: kit.
- [x] A folder with more than 5000 entries shows the first 5000 and is marked: real core.
- [x] Letters, their words, and the strongest color on each folder: kit, with every case of the web tests.
- [x] A repository in a repository has its own colors; its branch, or its commit without one: kit, real core.
- [x] Ignored files are marked: real core.
- [x] How they look: scenes `files-clean` and `files-messy`.
- [x] A file that comes or goes on disk shows by itself, after one read for many changes: kit, real core.
- [x] A workspace folder that is gone says why, and Refresh brings it back: kit.
- [x] Folders added to the workspace and taken out: kit.

What a person does:

- [x] A click opens a file, or opens and closes a folder; Cmd and Shift only select; a double click pins; a deleted
  file says where to restore it: kit, as rules.
- [x] A double click on a folder ends as in the current app: kit, for the three toggles it makes.
- [ ] The clicks themselves on the tree: not checked, by hand.
- [x] Return, Shift+Up and Shift+Down, also past both ends: kit, as rules.
- [ ] Their keys: not checked, by hand.
- [x] Select Opened File opens the folders down to it, and tells when it is not listed: kit, real core.
- [ ] It scrolls the row to the middle: not checked, by hand.
- [x] Collapse All: kit.
- [x] The buttons in the panel's title: scene `files-clean`, for how they look.
- [ ] Pressing them: not checked, by hand.
- [x] The commands of Cmd+B and View > File Icons: window.
- [x] The panel moves to the other side with its rows: kit, window, scene `shell-icons-moved`.

Icons:

- [x] The name first, then the longest extension, light icons in a light theme: kit, with every case of the web tests.
- [x] A set is read only while it is chosen, the other one goes first, and a late read never wins: kit.
- [x] Every icon that a set names has its picture, and every color of Minimal is the one of `minimal.css`: kit.
- [x] Every color of Minimal is a token of the library: window.
- [x] The pictures of a set that was left are let go: library (`IconTests`).
- [x] How they look, in the panel and in Changes: scenes `files-minimal` and `files-material`.
- [x] The app has the sets in its bundle: `build-app.sh` and `--check` (job A).

Edge cases of the plan:

- [x] 3000 files in one folder, and 3000 rows opened and closed ten times, which leave nothing behind: real core, kit.
- [ ] Scrolling them: not checked, by hand.
- [x] A nested repository's own colors: real core.
- [x] A link to a folder, a link to its own parent, a broken link: real core. The one to its parent opens level by level.
- [x] Names in every script: real core.
- [x] Two names that differ only in how é is written are two rows with their own colors: kit, and real core on Linux. In
  `NTree` they are one (G35).
- [x] A small window: window, scene `shell-narrow`.
- [x] Light and dark: window, scenes.

Compared with the current app's source: the labels "Add Folder to Workspace...", "Select Opened File (open a file
first)" and "This folder is empty." are the same, and so are Cmd+B, Return and Shift+Down.

## Done

- Kit: `FileTree` (with `TreeEntry`, `FileNode`), `FolderListings`, `FileTones`, `FileRowLook`, `TreeSelection`,
  `FoldersToOpen`, `RevealWords`, `IconMap` (with `FileIcon`, `FileIconTone`), `PathKey`, `FilesStore`, `FileIconStore`,
  `CoreClient.listDirectories`, `WorkspaceStore.listingVersion`.
- App: `FilesPanel`, `FileIcons` (one set for all windows), `MainWindow.openFile(_:pin:)`, the commands of Cmd+B and
  View > File Icons, icons in the Changes list, the icon sets in the app's `Contents/Resources/file-icons`.
- Library: a double click on a folder of `NTree` looks at what is open now, not at the row as it was drawn; before, a
  closed folder ended closed where the current app ends with it open. `NFileIcon.forgetPictures()`.
- Scenes `files-clean`, `files-messy`, `files-minimal`, `files-material`, and the step `clickFile`.

## Differences from the current app

- Hidden, the panel remembers which folders were open and what was selected; there it starts from nothing. It still
  frees what it read, and showing it takes the same one call for each workspace folder.
- Refresh also reads a workspace folder that could not be read the first time; there it stays gone until it is opened
  again.
- With nested workspace folders, taking the outer one out keeps the inner one's rows.
- The branch beside a repository stands half a point higher.
- An answer for a folder that was closed meanwhile is dropped; there it stays in memory.

## Left

- `real_files` is not typed yet: it belongs to search and recent files (parts 25 and 26).
- Opening a file only marks it as the opened one: its tab comes in part 16, its text in part 17. Both use
  `MainWindow.openFile`.
- The menus, file operations and drags (part 15): `FileTree.apply(_:)` for moves, `forget`, `TreeSelection.topLevel`,
  `rowAfterRemoval`, `all`, `following` and `RevealWords` are there with their tests, but nothing uses them yet.
- The LFS tag (part 48): `FileRowLook` takes the set.
- What the panel costs in memory: part 66.

## Decisions

- Paths are looked up as `PathKey`, by bytes. A `String` would take two files for one.
- The nodes are kept in the store and made again only when folders are read, opened or closed, or files deleted. A test
  counts it: a selection or new colors make none.
- The tones of a repository are kept by the hash of its status.
- `FileIconStore` is in the kit, so that Linux tests which set is held.

## By hand

- Open a folder with 3000 files and scroll it, by the wheel and by holding Down. Neither app jumps to a typed letter.
- Double-click a closed folder: it ends open. Double-click a file.
- Click a file, close its folders, press the crosshair: the row is in the middle and selected.
- Select with Cmd, Shift, Shift+Down; press Return on a folder and on a file.
- Press Cmd+B twice: the same folders are open. Drag the panel's icon to the other bar.
- View > File Icons: each level, in light and dark, with a second window open.
- Create, rename and delete a file in Finder while the panel shows its folder.
- Hover a letter, a dot, an ignored mark and a long name.

## Open questions

- For the owner: a bug of the shared core on Linux, so of the current app there. notify 8.2 also reports a file that is
  only opened (`Access(Open)`), and `attribute` in `src-tauri/src/watcher.rs` takes every event of a `.gitignore` for a
  change. Each status reads that file, so status and events follow each other without end, about ten times a second on
  CI. The Files panel, whose wait begins again with each event, may then never refresh. macOS does not report opened
  files. Recommended: leave out `EventKind::Access` in a pull request of its own into `develop`, as this plan only adds
  to `src-tauri`.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51888212553 | `feat` commit | F, W | passed |
| 51888212608 | `feat` commit | K | passed: 398 tests, none of this part's skipped |
| 51888212608 | `feat` commit | S | passed: the current app draws the four new scenes; one look of each was looked at |
| 51889168728 | `fe6d5aab` | F, W | passed |
| 51889169145 | `fe6d5aab` | K, L, P | passed; `NTree` and `NFileIcon` still match |
| 51889169145 | `fe6d5aab` | A | the app compiled, its 51 window tests passed, the scenes were drawn, the packed app answered ok; 1 of 398 kit tests failed, fixed |
| 51889169145 | `fe6d5aab` | S | `files-messy-dark` was not drawn, fixed |
| 51947001897 | `1008fe65` | F, W, S | passed |
| 51947001897 | `1008fe65` | K | the messy demo's test waited for the watcher to rest, see Open questions |
| 51947967440 | `cdad27bf` | K | repeated, to see what it waited for |
| 51948618456 | `5d095bc9` | K | passed, and 60 times more in a loop that is gone again |

- The kit test looked for "é" as one character, but Foundation writes a folder's name with two on a Mac.
- The scene's click went to a point. Most likely a deleted file's row came in between and moved the rows; it goes to
  the row itself now and waits until the folder is open.

The panel's rows were compared in the four new scenes: the same but for the half point above. The whole pictures match
at 93 to 95 %, because the banner of the merge (part 39) moves everything below it, and what else `missing` names.

The test waits for the folders it asked for now. That a change on disk is read after its wait is tested with a played
core, and with a real folder in "a file written meanwhile shows by itself".

**Not checked on macOS yet:** the commits after `fe6d5aab`. In the app and the kit they change only the words of
`FilesStore.unfinished`; the rest is tests and the current app's scene step.
