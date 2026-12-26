# Part 18: Split editor and sleeping tabs

## Goal

Editor groups beside and under each other, tabs moved between them, one text shared by two editors of a file, and
hidden tabs that let their views go.

Features finished here: `split-editor`, `unload-hidden-tabs`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-17.md`.
- `library-gaps.md`: G14.
- What it must do, in `docs/wiki/`: `usage/Split-Editor.md`, `developer/How-the-Split-Editor-Works.md`,
  `usage/Unload-Hidden-Tabs.md`, `developer/How-Unloading-Hidden-Tabs-Works.md`.
- `src/lib/stores/editorGroups.ts`, `groupLayout.ts`, `tabSleep.ts`.
- `src/lib/views/EditorGroupContent.svelte`.
- `src/lib/editor/sharedDocs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NSplitGrid`, `NTabStrip`, `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the groups, their layout and which tab to let go.
3. Share one text store between two text views: an edit, undo and the unsaved mark show in both.
4. Close G14: the active group follows the keyboard.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `EditorGroupsTests`, `GroupLayoutTests`, `TabSleepTests`, `SharedDocsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The same file in both groups,
  edited in turn; Closing the last tab of a group; A sleeping tab with unsaved text, a place and folds.
- Every job named under Known facts passes on the PR's last commit.
- G14: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Split, type in both, close one.
- Do not tick README Status: the advisor does after the merge.
