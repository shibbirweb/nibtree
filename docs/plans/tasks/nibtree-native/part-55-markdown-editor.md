# Part 55: Markdown: the rich editor

## Goal

Editing Markdown as a page, saving only what changed, and switching between the views without losing the place.

Features finished here: `markdown`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-54.md`.
- `library-gaps.md`: G24.
- What it must do, in `docs/wiki/`: `usage/Markdown-Editor.md`, `developer/How-the-Markdown-Editor-Works.md`.
- `src/lib/views/files/RichMarkdownView.svelte`.
- `ui/web/src/lib/markdown/rich/` (behavior to compare).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NMarkdownEditor`, `NFormatToolbar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Connect `NMarkdownEditor` to the file's shared text, undo and saving.
3. Close G24 as far as the library can; what stays is a line for the owner.
4. Try round trips: every Markdown file of `docs/wiki` opened, one word changed and saved.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `RichRoundTripTests`: after a change of one word, the diff of each wiki page is that one line.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Reference links and footnotes
  stay read only, with the reason shown; Input methods; Undo over a change of view.
- Every job named under Known facts passes on the PR's last commit.
- G24: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Write a page with a list, a table and code.
- Do not tick README Status: the advisor does after the merge.
