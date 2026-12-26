# Part 61 results: the MCP server and the command line tool

## Check list

"Laptop" is the native app built by `local-native` on 2026-12-27, tried on the messy demo with a home of its own and in
the background, never on port 48731. "Rust" and "kit" are tests, the kit's with the real core, on Linux. "Window" is a
test of `native/App`: macOS only, written and read, but not run yet.

The server:

- [x] A switch turned on starts it, off ends it and frees its port: kit.
- [x] An agent with the token is answered; without it 401, from a web page 403; a new token locks the old one out: kit.
- [x] The same settings are sent once, of quick changes only the newest: kit.
- [x] Settings that are not read yet, or cannot be read, never switch a running server off: kit.
- [x] A port that is taken: the app opens as usual, `cli status` says which port and exits with 2: laptop, Rust, kit.
  Tried with another listener, not with the current app itself.
- [x] The app quits while three pictures are asked for: all three came, it ended in half a second: laptop. While a
  picture never comes: Rust.
- [x] After quitting, `mcp.json` holds the token only: laptop.
- [ ] Two windows, the first one closed, then the switch: window test, not run yet.
- [ ] Switched off, no thread stays: the port is free and the server's code joins its thread; threads were not counted.
- [ ] `settings.json` changed by hand while the app runs: not tried. By the code nobody watches the file, so it counts
  from the next start.

The command line tool:

- [x] `status`, `tools`, `call git_status`, `call list_workspace`, `screenshot`, with only its own switch on too:
  laptop.
- [x] `clone --open workspace` and `--open window`, into a folder with a name that is not ASCII: laptop.
- [x] `nibtree-native` is linked and removed, and a `nibtree` of the current app stays, both ways: Rust.

Pictures:

- [x] A window behind all others, light and dark, 2800 x 1760 pixels; Orca kept the keyboard: laptop, looked at.
- [x] Refused, late, no window, an answer to another request: Rust.
- [ ] A window in the Dock: the window test takes one off the screen, not run yet; the Dock itself was not tried.

I looked at the pictures in light and dark: header, Changes with 39 files, the empty editor with its hints, the Files
panel and the status bar are drawn, nothing is blank or cut. After the clone the second folder and its toast are there.
No scene is new, so there is nothing to put beside the current app.

## The kit's tests that stood still

A cause that fits is found and fixed. It is not proven to be the one of run 52009636803: its log lacks the names.

- What fits: leaving a window or folder keeps the texts that are not saved, and asks when that takes too long. The tests
  had set that limit to 500 ms. All tests of the stores share the main thread, so on a busy Mac it can pass. Then the
  question comes, no test answers it, and the wait for an answer did not end when the test's time limit cancelled it.
  No thread works meanwhile, as in the dump.
- Fixed: a question ends, with "cancelled", when the task that asked is cancelled (`WindowDialogs`), so a test like that
  fails with its name. The limit for keeping texts is one of its own now, `keepLimit`, still 2 seconds in the app and
  60 in the tests. `slowDisk` in `UnsavedTextsTests` shows the question and its end.
- Ruled out by the dump: a lock, a blocked core thread, `git` run by a test, and a folder watcher (none was alive).
- On macOS the step now runs in a terminal (`script`), so the next log names every test. Not run yet.

## Done

- Rust: `src-tauri/src/native/mcp.rs` (`NativeHost`, `Pictures`), `native_mcp_picture` in the bridge, the link's name
  in `mcp/install.rs`.
- Kit: `Mcp/McpServer`, `McpToolStates`, `McpConnect`, `CoreClient+Mcp`, `Types/Mcp.swift`.
- App: one `McpServer` in `WindowController`; `MainWindow+Tools.swift` answers for pictures and clones; `Presence` with
  `NIBTREE_IN_BACKGROUND=1`.
- `native/scripts/check-mcp.sh`: job A runs it on the packed app. It passed on the laptop with the debug build.

## Decisions

- `mcp.json` may hold `error` beside `pid`, as the tool has no other way to learn why no server runs. Only the native
  app writes it; the current app's file is as before.
- Agents know the server as `nibtree-native`, and the examples say `nibtree-native cli`, as in D15: both apps can be
  connected at once.
- `toolStates.ts` and `connect.ts` are ported now with their tests, though part 63 has the screens.

## Differences and notes

- The words of `take_screenshot` and of the tool's help speak of the Screen Recording permission and of `nibtree cli`.
  The native app needs no permission. The shared text stays.
- A picture has no window buttons, menus or sheets: they are not the window's own views.
- The first push held `.local-core.log`, the list of crates of a local build; the next commit took it out. It had no
  path or secret in it. `local-native` leaves it in the worktree while it builds: add files by name then.

## Left

- Part 62: the tools of the window; `mcpRegisterUiTools` and `mcpUiRespond` are there. Until then the 49 tools of the
  core that start on are listed.
- Part 63: the settings sections and the dialog, over `McpServer.status` and `problem`.
- Only macOS can prove: `McpWindowTests`, the kit's step in a terminal, `check-mcp.sh` on the packed app, Rust on macOS.

## By hand

- Connect an agent: `claude mcp add` with the line of `McpConnect.claudeCommand`, the token is in `mcp.json`.
- Both apps at once with the same port, then `NibtreeNative cli status`.
- A picture of a window in the Dock.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52009636803, attempt 1 | `45f60cb8` | A | the log that was read: about 105 tests without an end in it |
| 52023660932 | `da57a2d1` | K, R (Linux and Windows), S | passed, 647 tests in K |

The run of the last push is on the pull request: it cannot be named in its own commit.
