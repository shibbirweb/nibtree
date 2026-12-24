# Part 23: Folding, sticky scroll, minimap and marks on the scroll bar

## Goal

The pieces around the text that help in long files.

Features finished here: `code-appearance`, `code-editing`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-22.md`.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`,
  `usage/Editing-Code.md`, `developer/How-Editing-Code-Works.md`.
- `src/lib/editor/stickyScroll.ts`, `stickyScope.ts`, `minimap.ts`, `minimapModel.ts`, `scrollMarkers.ts`,
  `features.ts` (folding).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Folding in the library: ranges by brackets and indentation, the arrows in the gutter, the row that stands for a
   fold.
3. Sticky scroll and the minimap as extensions.
4. Marks on the scroll bar for finds, changes and conflicts, with the sources later parts feed. Add the scene
   `editor-overlays`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `StickyScopeTests`, `MinimapModelTests`, `ScrollMarkersTests` from the web tests; folding: a fold survives an
  edit above it, a find opens it.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A 4000-line file scrolled fast;
  Folds inside folds; A file with no indentation.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Scroll the long file with everything on.
- Do not tick README Status: the advisor does after the merge.
