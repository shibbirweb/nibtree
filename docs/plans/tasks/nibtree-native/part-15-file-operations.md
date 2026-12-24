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

To be written just before this part starts.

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
