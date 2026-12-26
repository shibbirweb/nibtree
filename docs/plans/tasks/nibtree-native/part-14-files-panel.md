# Part 14: Files panel and file icons

## Goal

The tree of every open folder with lazy loading, git colors, ignored files, icons at the three levels, and reveal of
the open file.

Features finished here: `files-panel`, `file-icons`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-13.md`.
- What it must do, in `docs/wiki/`: `usage/Files-Panel.md`, `developer/How-the-Files-Panel-Works.md`,
  `usage/File-Icons.md`, `developer/How-File-Icons-Work.md`.
- `src/lib/views/files/FileExplorer.svelte`, `explorerTree.svelte.ts`, `folderListings.ts`, `tones.ts`,
  `selection.ts`.
- `src/lib/fileIcons/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Folders load only when opened, and what is loaded follows the watcher (`watchExplorer.svelte.ts`).
- The icon sets are made by `scripts/file-icons.ts` for the web page; the native app needs the same files in its
  bundle, checked fresh by CI.
- Commands it uses: `list_directories`, `real_files`.
- Components it is made of: `NTree`, `NTreeRow`, `NFileIcon`, `NRenameField`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

Read 2026-12-26 at part 13's end. Names are fixed; what is inside may change when the compiler says so.

- Kit, `Types/Files` and `CoreClient+Files`: `FolderListing`, `DirEntry` and `listDirectories(rootPath, dirPaths,
  repoRoots, known)` (`src-tauri/src/git/files.rs`), checked against the real core as in `RealCoreTests`. `real_files`
  belongs to search and recent files: leave it to the part that asks for it, and say so.
- Kit, `Rules/`: `FileTree` (`explorerTree.svelte.ts` without its calls, `folderListings.ts`), `FileTones` (`tones.ts`,
  `workspaceChanges`), `FileRowLook` (`explorerLook.ts`), `TreeSelection` (`selection.ts`), `FoldersToOpen`
  (`locate.ts`), `IconMap` (`iconMatch.ts`). Every case of the web tests, by the names under Done when.
  `minimalSource.ts` only makes the files: `MinimalSourceTests` checks the made `map.json` instead (each glyph it names
  has its SVG, each tone its token).
  - The web sorts by `toLowerCase()` and `<`, which is by UTF-16 code units: not `localizedCompare`, not Swift's `<`.
    The core sorts already; this order is only for deleted files put between the others.
  - A `String` takes two spellings of "é" for one, in `==`, `Set` and `Dictionary` alike. A Mac's own disk cannot hold
    both in one folder, a case-sensitive or network disk can: compare by bytes as `WorkspacePaths` does (`FilePath`),
    and look at what `NTree` does with two such ids. If it takes them for one row, write a gap, do not rebuild it.
  - `isInside`, `join`, `relative`, `moved` are in `WorkspacePaths`. Do not write them again.
- Kit, `Stores/FilesStore`, one for each window, beside `ChangesStore`: what `ExplorerTree` holds (children, open
  folders, truncated, errors by root, selection) and its calls.
  - One call for each workspace folder, stamps for what is loaded, and an older answer never over a newer one; one that
    comes after its folder closed is dropped.
  - `WorkspaceStore` drops `RefreshPlan.workspace(event).listing` today: `workspaceChanged` returns unless `rescan`.
    Give it a `listingVersion` as in `repo.svelte.ts` (lines 449 and 894). A refresh waits 250 ms, and the next
    event starts the wait again. Repositories that appear or go refresh it too, as they change icons and ignored files.
  - A hidden panel reads nothing: the web's is unmounted then and starts from nothing. Keep the open folders over a
    hide if it costs no call; say what you chose.
  - Closing a folder drops what was loaded below it. A test counts what is held after 3000 rows were open and closed.
- Speed: 3000 rows are the case to think of. `NTree` works its rows out in every `body`, so keep the nodes in the store
  and make them again only when children, open folders or deleted files change, not with each selection or status.
  Tones are worked out once for each status, as the web's `repoCache` does. A pointer that moves over rows must not
  make the nodes again.
- App, `FilesPanel` in `PanelContent`'s `.files`: header with Add Folder, Select Opened File, Collapse All, Refresh and
  hide, in that order; `NTree` with `customIcon`, `detail` (branch or short id; `5000+`) and `decorate`; "This folder is
  empty." once read; the error of a single root in place of the tree.
  - A click opens a file or opens and closes a folder; Cmd and Shift only select. A deleted file says its toast. Return
    is a click, a double click pins, Shift+Up and Shift+Down extend. `NTree` has a selection and an anchor of its own
    (`NRowPick`): the store follows its bindings, and the anchor after a Cmd+click is the row clicked last.
  - `NTree` opens a folder on a double click by itself while the click has toggled it already: check that a double
    click on a folder ends as in the current app.
- **Opening a file has no target yet** (tabs in part 16, text in 17). Put one seam in: `openFile(path, pin:)` on the
  window, which keeps the path as the opened file. The row's highlight, following it and Select Opened File work with
  that and are tested. The editor area stays as it is; name it in `missing`.
- Not here: the context menu, keys for file operations, drags and drops (part 15): leave `draggable` off, no menu, and
  Cmd+C and the like do nothing. The LFS tag comes with part 48: `FileRowLook` takes the set, empty for now.
- Commands: take the four of part 14 out of `WaitingCommands` and make them work: the Files panel (Cmd+B), and View >
  File Icons with its three levels.
- Icons: `static/file-icons` stays the only copy. `build-app.sh` copies it into `Contents/Resources/file-icons` before
  signing, with the LICENSE; tests and the picture program, which run outside the bundle, find the folder in the
  repository. One place in `NibtreeScreens` knows both. `ci.yml` checks the set's freshness already; `build-app.sh`
  fails when `map.json` is not there, and `StartCheck` looks for it in the bundle.
  - `FileIcons`, one for the app, not for each window: reads the map only while a set is chosen, off the main thread,
    lets the other set go first, and a late read never wins. `NFileIconView` is `.image(url)` or `.mask(url, tone:)`;
    the tones are the classes `fi-t-*` of `minimal.css`: a table in Kit, with a test that every tone in the map has one.
    A name that is not `[a-z0-9_.-]+` gives the plain icon, as in the web.
  - Look at what `NFileIconImages` keeps when the set or the theme changes: the images of a set that was left must go.
  - The Changes list shows icons too (`FileTypeIcon` with `plain` off): `ChangesRow` gets them here.
- `native.yml`: a change in `static/file-icons` must start jobs K and A. Check the paths of the Changes job.
- Scenes, both apps: `files-clean`, `files-messy` (folders open down to the nested repository; deleted, ignored,
  conflicted, long and non-ASCII names), `files-minimal`, `files-material`, one of them light if the pictures are not
  made in both already. Most older scenes show the panel at the right: take it out of their `missing`.
- `NTree` and `NFileIcon` were matched as components; in a window a panel of another width is new. A difference goes
  into `library-gaps.md`, and is fixed in the library only if it is small.
- Write what the panel costs in memory if the pictures' or the start check's log shows it; else leave it to part 66.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the listing, the tones, the selection and the icon match.
3. Put the icon sets in the app bundle without a second copy of their source.
4. Build the panel; add the scenes `files-clean` and `files-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `FolderListingsTests`, `TonesTests`, `SelectionTests`, `LocateTests`, `RevealTests`, `ExplorerLookTests`,
  `IconMatchTests`, `MinimalSourceTests`: the cases of the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: 3000 files in one folder; A
  nested repository's own colors; Links to folders, and a link to its own parent; Names in every script, and two that
  differ only in é composed or not.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Scroll the big folder, type to jump, reveal a file.
- Do not tick README Status: the advisor does after the merge.
