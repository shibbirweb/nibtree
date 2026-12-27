# Part 54: Markdown: preview and split view

## Goal

Markdown beside its preview with both scrolled together, images, links, task boxes, the format toolbar and diagrams.

Features begun or continued, not finished: `markdown` (until part 55).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-53.md`.
- `library-gaps.md`: G23.
- What it must do, in `docs/wiki/`: `usage/Markdown-Editor.md`, `developer/How-the-Markdown-Editor-Works.md`.
- `src/lib/views/files/MarkdownPreview.svelte`, `MarkdownToolbar.svelte`, `markdownPane.svelte.ts`,
  `previewSource.ts`.
- `src/lib/markdown/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NMarkdownPreview` needs an `NMarkdownSourceView` for the scrolling and gets images as `data:` or `file:` addresses.
- Mermaid is a JavaScript library. README Decision D13 says how it is drawn.
- Components it is made of: `NMarkdownPreview`, `NFormatToolbar`, `NSplitPane`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the view mode, the links and the toolbar's edits.
3. Close G23: the drawer of D13, made only for a page with a diagram and let go when idle.
4. Build the split view. Add the scenes `markdown-split` and `markdown-mermaid`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tool `set_markdown_mode` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and take it out of `later` in
   `ToolDefsTests`. Add `markdownMode` to the MCP tool `get_app_state`.

## Done when

- Tests: `ViewModeTests`, `PreviewSourceTests` from the web tests; a link to a heading, a file and a web page; an
  image outside the open folders is refused.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A broken diagram; A README of
  4000 lines; HTML with a script in it runs nothing; A table wider than the page.
- Every job named under Known facts passes on the PR's last commit.
- G23: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Open the project's own README and wiki pages.
- Do not tick README Status: the advisor does after the merge.
