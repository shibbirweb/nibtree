# Part 51: Scripts and Git Console

## Goal

The Scripts tool window with its runs and Node versions, and the Git Console.

Features finished here: `scripts`, `git-console`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-50.md`.
- What it must do, in `docs/wiki/`: `usage/Scripts.md`, `developer/How-Scripts-Work.md`, `usage/Git-Console.md`,
  `developer/How-the-Git-Console-Works.md`.
- `src/lib/scripts/`, `src/lib/terminal/runs.ts`, `RunView.svelte`.
- `src/lib/console/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `list_project_scripts`, `list_node_versions`, `run_script`, `git_console_entries`,
  `git_console_clear`, `git_console_set_enabled`.
- Components it is made of: `NTree`, `NMenu`, `NTerminalView`, `NVirtualList`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the two models and the Node version rules.
3. Build the Scripts window and its run tabs.
4. Build the console. Add the scenes `scripts` and `git-console`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tools `list_scripts`, `run_script` and `stop_run` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and
   take them out of `later` in `ToolDefsTests`. Add `scripts`, `run` and `gitConsole` to the panels of the MCP tool
   `show_panel`.

## Done when

- Tests: `ScriptsModelTests`, `ScriptRunTests`, `NodeVersionTests`, `RunsTests`, `ConsoleModelTests` from the web
  tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A package.json that does not
  parse; A script that never ends, stopped; A git command with 10,000 lines of output.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Run a script and stop it.
- Do not tick README Status: the advisor does after the merge.
