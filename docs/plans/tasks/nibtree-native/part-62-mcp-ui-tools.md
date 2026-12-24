# Part 62: MCP tools that act on the window

## Goal

The tools that open files, panels and dialogs, read the app's state, and run menu commands.

Features finished here: `mcp`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-61.md`.
- What it must do, in `docs/wiki/`: `usage/MCP-and-CLI.md`, `developer/How-MCP-and-CLI-Work.md`.
- `src/lib/mcp/toolDefs.ts`, `handlers.ts`, `args.ts`, `appState.ts`, `fileTools.ts`, `menuCommands.ts`, `bridge.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `layoutDebug.ts`, `perf.ts` and `run_script` look into a web page. The native app leaves them out and does not list
  them.
- Commands it uses: `mcp_register_ui_tools`, `mcp_ui_respond`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the definitions and arguments; list each tool as kept, changed or left out, with the reason.
3. Port the handlers over the native stores.
4. Answer every request, also after an error.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `McpArgsTests`, `ToolDefsTests`, `FileToolsTests`, `MenuCommandsTests` from the web tests; each kept tool
  called once through the real server.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A tool for a window that closed;
  A tool while a dialog is open; A path outside the open folders is refused.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Let an agent open a file and show a diff.
- Do not tick README Status: the advisor does after the merge.
