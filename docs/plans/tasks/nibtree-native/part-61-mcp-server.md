# Part 61: MCP server and command line tool

## Goal

The server, its settings and tool switches, recent calls, and the command line tool, for the native app's own folder.

Features begun or continued, not finished: `mcp` (until part 62).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-19.md`.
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

Read 2026-12-27. This part comes right after part 19 (D20), so that every later part can be tried by hand through the
server. So it is the server and the command line tool only. The settings sections and the dialog "Available MCP Tools"
move to part 63: until then `settings.json` turns things on. Step 3 below is only the store then.

**Rust, additions only** (`src-tauri/src/native/mcp.rs`, new):

- `NativeHost` implements `mcp::Host` over the runtime's `HostApp`: `emit` to all, `emit_to` to one window,
  `window_ready` when the window book (`state.window_book()`) has a window and the app is not quitting. `native::start`
  attaches it, as `lib.rs` does with `TauriHost`.
- A picture: the host sends the event `mcp-picture-request` `{ requestId }` to the asked window, else the one focused
  last, else the first, and waits at most 10 seconds. Swift answers with the bridge's own call `native_mcp_picture`:
  request id and ok or a message as arguments, the PNG as raw bytes. No sixth C function, no shared command. The wait is
  on the server's thread, never on a tokio one. A late answer is dropped; an answer for an unknown id does nothing;
  `shutdown` wakes who waits. Look at `mcp/bridge.rs`: the same pattern.
- `is_window_call` lets only names with `native_window` through: route the new name beside it, with its own check.
- D15: `mcp/install.rs` has `LINK_NAME` fixed as `nibtree`. For the native folder name (`home::dir_name()`) the link is
  `nibtree-native`. It must never replace, nor call its own, a `nibtree` link of the current app: test both ways.
- The text of `take_screenshot` speaks of the Screen Recording permission. The native app needs none. Leave the shared
  text; note it in the results.

**Kit** (`Mcp/`, no AppKit, so Linux tests it with the real core):

- `CoreClient+Mcp.swift`: `mcpConfigure`, `mcpStatus`, `mcpTools`, `mcpRegenerateToken`, `mcpActivity`, `cliInstall`,
  `cliUninstall`, `mcpRegisterUiTools`, `mcpUiRespond`, the picture's answer; types in `Types/Mcp.swift`, each with its
  `ReplyCheck`.
- `McpServer`, one for the app, not one per window (two windows would start the server twice). It is told the
  preferences of a window each time they are read or change, and calls `mcp_configure` only when one of the four
  (`mcpEnabled`, `cliEnabled`, `mcpPort`, `mcpTools`) differs from what it sent last. Calls go one after the other and
  the newest wins. Nothing is sent before the settings were really read: defaults would switch a running server off.
- A port that is taken is not an error to show in a dialog: `McpStatus.error` keeps it, and `cli status` says it.

**App**: `WindowController` owns the `McpServer` and passes on each window's settings, also when the first window has
closed. `MainWindow` answers `mcp-picture-request` with `WindowPicture.draw` and `png` (they exist; the app's pictures
use them). A window in the Dock or behind others is drawn too. An error is answered as well, never silence.
`mcp-open-folder` (after `clone_repository`) opens the clone in this window, or adds it with mode `workspace`, through
the stores that File > Open Folder uses.

**Starting without taking the keyboard**: `NIBTREE_IN_BACKGROUND=1` in the environment makes the app show its windows
behind others and never call `activate()`. The local tests start it on the owner's Mac while they work.

**Tests**:

- Rust: a host with a played Swift side: answered, refused, late, no window, shutdown while waiting.
- Kit, on Linux with the real core and a home of its own: configure on a free port; `POST /mcp` with the token answers
  `tools/list`, without it 401, with an `Origin` 403; the switch off frees the port; a port taken by another listener
  gives `error`, and freeing it and configuring again works; the same settings twice send one call.
- Job A: the packed app starts with a home of its own, a `settings.json` with both switches on, a free port and the
  messy demo as its folder. Then `NibtreeNative cli status`, `cli tools`, `cli call git_status repoPath=...` and
  `cli screenshot x.png` with the same home. The picture must have the window's size and more than one color. Quit it
  with a normal terminate, and check that `mcp.json` no longer holds a port.
- Look at the screenshot yourself, from `local-native` or from the run. Say in the results which.

**Edge cases**: both apps at once with the same port (the current app has 48731: the native one must say so, not hang);
settings changed by hand in the file while the app runs; two windows, the first one closed; the app quits during a call.

**Building here**: README D19. No test may use port 48731 or the real `~/.nibtree*`.

### First, a small one: the kit's tests stood still again on macOS

Run 52009636803, attempt 1, job "Native app", step "Build and test the kit": it ran into its 15 minutes. Part 19 changed
nothing there, and the next run (52017808062) passed all 628 in 11 seconds. What the log of the first one says:

- The dump after five minutes shows no thread at work: every `nibtree-core` worker is parked, the main thread waits in
  its run loop, and no Swift thread runs. So it is no lock. One or more tests wait for something that never comes, such
  as a reply, an event or the end of a stream. That may be a fault of the app and not only of a test.
- Which test is not known: `swift test` writes through a pipe, so the last lines were lost, in the middle of one. About
  105 tests have no end in the log, all of them among those that end last in a good run.

Do in this part, before the rest:

1. Let that step write each line at once, as the job "Code colors" does with `script`, so the next log names the tests
   that did not end. On macOS it is `script -q /dev/null COMMAND`, and its exit code must still fail the step.
2. Read who waits without a time limit: tests that read an `AsyncStream` or a reply of the real core. If you find the
   cause, fix it with a test. If not, write what you ruled out in the results; do not guess, and do not only add a
   longer time limit.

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
