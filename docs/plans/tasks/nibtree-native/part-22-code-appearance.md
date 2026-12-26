# Part 22: How code looks

## Goal

White space marks, indent guides, bracket colors, rulers, font and weight, wrapping, zoom with the wheel, caret styles
and the active line.

Features begun or continued, not finished: `code-appearance` (until part 23).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-21.md`.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`.
- `src/lib/editor/whitespace.ts`, `indentGuides.ts`, `bracketColors.ts`, `bracketDepth.ts`, `ruler.ts`,
  `activeLine.ts`, `wheelZoom.ts`, `wordWrap.ts`, `featurePlan.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The first try's memory spikes in the web view came from overlays as tall as the text; here each mark is drawn only
  for the rows in view.
- Components it is made of: `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port which feature is on for which file (`featurePlan`).
3. Draw the marks in the library as `NCodeEditorExtension`s, one file each, only for the visible rows.
4. Add the scene `editor-marks`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WhitespaceTests`, `IndentGuidesTests`, `BracketColorsTests`, `BracketDepthTests`, `RulerTests`,
  `ActiveLineTests`, `WheelZoomTests`, `FeaturePlanTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Tabs and spaces mixed; Wrapped
  lines; A line of 10,000 characters; Right to left text.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Switch each setting in the file and look.
- Do not tick README Status: the advisor does after the merge.
