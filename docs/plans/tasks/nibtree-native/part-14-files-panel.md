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

To be written just before this part starts.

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
