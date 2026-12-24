# Part 24: Find and replace in a file

## Goal

The find bar in every editor: case, word and pattern, count, next and previous, replace one and all, select all
matches.

Features begun or continued, not finished: `find-replace` (until part 26).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-23.md`.
- What it must do, in `docs/wiki/`: `usage/Find-and-Replace.md`, `developer/How-Find-and-Replace-Works.md`.
- `src/lib/editor/findPanel.svelte.ts`, `findModel.ts`, `FindBar.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The page searches with JavaScript patterns; Swift has its own. The differences (lookbehind, named groups, `$1`) need
  a test each.
- Components it is made of: `NFindBar`, `NFloatingFindBar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready;
  after the merge, everything (milestone 3).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the find model, with patterns that behave like the current app's.
3. Build the bar over the editor, with its marks in the text and on the scroll bar.
4. Add the scene `editor-find`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `FindModelTests` from the web tests, and the pattern differences.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A pattern that matches nothing
  at every place; A bad pattern; 10,000 matches; Replace all is one undo step.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 3.
- Do not tick README Status: the advisor does after the merge.
