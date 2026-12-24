# Part 50: Terminal features

## Goal

Split panes, terminals in editor tabs, the list, find, links to files and web pages, drops, themes, and memory per
terminal.

Features finished here: `terminal`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-49.md`.
- `library-gaps.md`: G21, G22.
- What it must do, in `docs/wiki/`: `usage/Terminal.md`, `developer/How-the-Terminal-Works.md`.
- `src/lib/terminal/splitPanes.ts`, `terminalTabs.ts`, `find.ts`, `fileLinks.ts`, `terminalLinks.ts`, `dropPaths.ts`,
  `theme.ts`, `terminalMemory.ts`, `TerminalList.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `gpuStatus.ts`, `gpuRenderers.svelte.ts` and `terminalStash.ts` serve the web view's graphics process and Clear
  Cache; the native app needs neither.
- Commands it uses: `terminal_memory`, `terminal_close_all`.
- Components it is made of: `NTerminalView`, `NFloatingFindBar`, `NSplitPane`, `NEditorTab`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Close G22 and the links of G21 in the library.
3. Port the panes, tabs, links and drops.
4. Build the list and the find bar. Add the scene `terminal-split`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SplitPanesTests`, `TerminalTabsTests`, `TerminalFindTests`, `FileLinksTests`, `DropPathsTests`,
  `TerminalThemeTests`, `TerminalMemoryTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A link over two rows; A path
  with spaces and a line number; A terminal moved to an editor tab and back keeps its text.
- Every job named under Known facts passes on the PR's last commit.
- G21, G22: closed in `library-gaps.md`, or each one's rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Click a compiler error's path.
- Do not tick README Status: the advisor does after the merge.
