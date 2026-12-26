# Part 33: Change marks and the peek in the editor

## Goal

Marks beside changed lines while typing, a click that shows the old text, and revert, stage and copy from there.

Features finished here: `change-peek`.

Features begun or continued, not finished: `revert-change` (until part 36).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-32.md`.
- `library-gaps.md`: G19.
- What it must do, in `docs/wiki/`: `usage/Change-Peek.md`, `developer/How-the-Change-Peek-Works.md`,
  `usage/Revert-a-Change.md`, `developer/How-Reverting-a-Change-Works.md`.
- `src/lib/editor/lineDiff.ts`, `revertLines.ts`.
- `src/lib/views/files/changePeek/`, `src/lib/views/files/fileGitInfo.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `line_change_marks`, `base_file_version`, `read_base_file`, `read_head_file`.
- Components it is made of: `NCodeEditor`, `NPeekPanel`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the marks and the peek's model.
3. Draw the marks in the gutter as an extension; feed the scroll bar's marks (part 23).
4. Close G19, build the peek between the lines, and add the scene `change-peek`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `LineDiffTests`, `RevertLinesTests`, `PeekModelTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Deleted lines at the start and
  the end; An untracked file has no marks; Marks after a commit from outside.
- Every job named under Known facts passes on the PR's last commit.
- G19: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Revert one change from the peek, then undo.
- Do not tick README Status: the advisor does after the merge.
