# Part 31: Diffs

## Goal

A changed file opens as a diff in the four looks (side by side, connected, aligned, inline), with folding, white space
options, navigation and the toolbar. Reading only; staging comes next.

Features begun or continued, not finished: `diffs` (until part 56), `inline-diffs` (until part 32), `aligned-diffs`
(until part 32).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-30.md`.
- What it must do, in `docs/wiki/`: `usage/Diffs.md`, `developer/How-Diffs-Work.md`, `usage/Inline-Diffs.md`,
  `developer/How-the-Inline-Diff-Works.md`, `usage/Aligned-Diffs.md`, `developer/How-the-Aligned-Diff-Works.md`.
- `src/lib/diff/GitDiffView.svelte`, `DiffView.svelte`, `DiffToolbar.svelte`, `diffSource.ts`, `split.ts`,
  `splitChunks.ts`, `foldModel.ts`, `inlineDoc.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NDiffView` marks the same words as CodeMirror's merge package, whose rules it ports. The app gets its hunks from
  Rust; which of the two decides a chunk must be the same as today.
- Commands it uses: `get_file_diff`, `revisions_file_diff`, `compare_with_worktree`.
- Components it is made of: `NDiffView`, `NDiffFrame`, `NMergeConnector`, `NToolbar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the source, the split and the folding.
3. Build the diff tab with its toolbar and remembered choices; Escape and next or previous file.
4. Add the scenes `diff-side`, `diff-aligned` and `diff-inline` on the messy demo.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tool `show_changes_diff` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and take it out of `later` in
   `ToolDefsTests`. Add `diffSelection` to the MCP tool `get_app_state`.

## Done when

- Tests: `DiffSourceTests`, `SplitTests`, `SplitChunksTests`, `HunkDiffTests`, `FoldModelTests`, `FoldLabelTests`,
  `InlineDocTests`, `DiffToolbarTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A new, a deleted, a renamed and
  an empty file; Only line ends changed; no line break at the end; A 4000-line file with 300 changes; A nested
  repository's file.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Read the same diffs in both apps.
- Do not tick README Status: the advisor does after the merge.
