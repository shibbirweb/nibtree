# Part 61: MCP server and command line tool

## Goal

The server, its settings and tool switches, recent calls, and the command line tool, for the native app's own folder.

Features begun or continued, not finished: `mcp` (until part 62).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-60.md`.
- What it must do, in `docs/wiki/`: `usage/MCP-and-CLI.md`, `developer/How-MCP-and-CLI-Work.md`.
- `src/lib/mcp/mcpStore.svelte.ts`, `connect.ts`, `toolStates.ts`, `McpToolsDialog.svelte`.
- `src/lib/views/settings/McpSettings.svelte`, `CliSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The server needs a `Host` (`src-tauri/src/mcp/host.rs`): events, whether a window is ready, and a picture of a
  window. The browser version attaches none.
- `cli_install` puts `nibtree` on the path. Both apps want that name. README Decision D15.
- Commands it uses: `mcp_configure`, `mcp_status`, `mcp_tools`, `mcp_regenerate_token`, `mcp_activity`, `cli_install`,
  `cli_uninstall`.
- Components it is made of: `NSettingRow`, `NSwitch`, `NDialog`, `NCodeBlock`.
- CI (`ci.md`): C, K, F and W on every push of the draft, with R; then A and RM on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Attach a native `Host`; the picture comes from Swift, drawn from the window itself.
3. Port the store and build the two settings sections and the dialog.
4. Check `cli status` against the built app in job A.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: Rust: the native host. Swift: `McpConnectTests`, `ToolStatesTests` from the web tests; the server answers
  with the token and refuses without.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The port is taken by the current
  app; Both apps run at once; Switched off, no thread stays.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Connect an agent to the native app.
- Do not tick README Status: the advisor does after the merge.
