# Part 49: Terminal

## Goal

A shell in the bottom panel: start, type, output with flow control, resize, tabs, exit, and programs that take the
whole screen.

Features begun or continued, not finished: `terminal` (until part 50).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-48.md`.
- `library-gaps.md`: G21, G27.
- What it must do, in `docs/wiki/`: `usage/Terminal.md`, `developer/How-the-Terminal-Works.md`.
- `src/lib/terminal/terminalStore.svelte.ts` (sessions), `terminalController.svelte.ts`, `outputFlow.ts`,
  `options.ts`, `keys.ts`, `fonts.ts`, `terminals.ts`, `TerminalPanel.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NTerminal` is the library's own engine, never tried with a real shell (`swift-ui-library/results/part-57.md`).
- The page answers about every 128 KB with `terminal_ack`; without it a terminal stops.
- Commands it uses: `terminal_shells`, `terminal_spawn`, `terminal_write`, `terminal_ack`, `terminal_resize`,
  `terminal_close`.
- Components it is made of: `NTerminalScreen`, `NTerminalView`, `NTabs`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the options, keys and flow control, and connect `NTerminal` to the stream.
3. Try real programs in a test: the output of `vim`, `less`, `htop`, `git log` and a progress bar, recorded and
   replayed. Fix the engine, G21 (cell width) first.
4. Build the panel. Add the scene `terminal`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tools `list_terminals`, `new_terminal` and `send_terminal_text` (`McpTools` in `native/Kit`,
   `src/lib/mcp/`), and take them out of `later` in `ToolDefsTests`. Add `terminal` to the panels of the MCP tool
   `show_panel`. Add `terminals` and `bottomPanel` to the MCP tool `get_app_state`.

## Done when

- Tests: `OutputFlowTests`, `TerminalOptionsTests`, `TerminalKeysTests`, `TerminalFontsTests`, `TerminalsTests` from
  the web tests; `TerminalReplayTests`: the screen after each recording equals one saved from the current app.
- Edge cases tried on the messy demo, each marked checked or not in the results file: 50 MB of output at once; Resize
  while output runs; Emoji, CJK and accents; A shell that ends by itself, and closing with a job running.
- Every job named under Known facts passes on the PR's last commit.
- G21, G27: closed in `library-gaps.md`, or each one's rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Work in vim, less and htop for a while.
- Do not tick README Status: the advisor does after the merge.
