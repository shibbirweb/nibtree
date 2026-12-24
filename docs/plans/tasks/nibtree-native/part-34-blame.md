# Part 34: Blame

## Goal

Blame beside the lines and at the end of the current line, with colors by age, the commit's card and Annotate Previous
Revision.

Features finished here: `blame`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-33.md`.
- What it must do, in `docs/wiki/`: `usage/Blame.md`, `developer/How-Blame-Works.md`.
- `src/lib/editor/blame.ts`, `blameModel.ts`, `inlineBlameLayout.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Unsaved text is blamed as it is (`git blame --contents -`), so blame moves with the edits.
- Commands it uses: `blame_file`, `blame_contents`.
- Components it is made of: `NCodeEditor`, `NPopover`, `NAvatar`, `NTime`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready;
  after the merge, everything (milestone 4).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the model and the layout.
3. Draw both forms as extensions, only for the rows in view.
4. Add the scene `blame-gutter`. Then go through the milestone's list in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `BlameModelTests`, `InlineBlameLayoutTests` from the web tests; blame of unsaved text on the messy demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A file with no commits; A
  4000-line file; Long author names; Blame while typing.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 4.
- Do not tick README Status: the advisor does after the merge.
