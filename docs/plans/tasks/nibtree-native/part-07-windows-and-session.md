# Part 7: Windows, titles and the session

## Goal

Several windows, each with its workspace, that come back at the next start, focus instead of opening a folder twice,
and close cleanly.

Features begun or continued, not finished: `workspaces` (until part 8).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-06.md`.
- What it must do, in `docs/wiki/`: `usage/Workspaces.md`, `developer/How-Workspaces-Work.md`.
- `src/lib/windows/windowSession.ts`, `windowActions.ts`.
- `src/lib/views/workspaceLife.svelte.ts`.
- `src-tauri/src/commands/window/desktop.rs` (behavior to copy).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `window_open`, `window_close`, `window_set_workspace` and `window_focus_owner` answer with an error outside Tauri;
  their bookkeeping (`WindowBook`, `Shown`, `session_to_json`, `restore_plan`) is plain Rust in
  `src-tauri/src/windows.rs`.
- Commands it uses: `window_startup`, and native calls around `windows.rs`.
- CI (`ci.md`): C, K, F and W on every push of the draft, with R; then A and RM on macOS once ready.

## Code

Read 2026-12-25 at part 6's end. Names are fixed; what is inside may change when the compiler says so.

- The window book stays in Rust, as `state.window_book()`: `windows_for_path` sends a path's events to the right
  windows, and the MCP server reads it later. Swift owns the real windows and tells the book what happens to them.
- Calls: names that begin with `native_window` never reach the shared command list. `src-tauri/native/src/bridge.rs`
  gives them to `src-tauri/src/native/windows.rs` (`native.rs` becomes a folder or gets a second file), so neither the
  current app nor the browser version gets a new command. No new C function.
  - `native_window_restore { screens, launchFolder }`: the windows to open at the start, `main` first, each with its
    label, what it opens and its place; the plan and the check of the place as in `restore_at_start`.
  - `native_window_open { folderPaths, workspaceFile }`: a new label and place (`cascade`), or the window that shows it.
  - `native_window_owner`, `native_window_shown { folderPaths, workspaceFile, title }`,
    `native_window_moved { bounds }`, `native_window_focused`, `native_window_closed`, `native_window_quit`.
- What `desktop.rs` keeps for itself but is no work of Tauri's (`save_session`, `write_session`, `publish`) moves to
  `commands/window.rs`, taking the state, so both apps use one copy. The current app must behave as before; say in the
  results file what moved.
- `release_tab` already takes a window out of the book, on a thread of its own. The session must still be right: the
  last window closed is kept, all windows open at Quit are kept, and nothing saves after Quit. Test these three orders.
- Places: the book counts from the top left of the first screen, downward; AppKit from the bottom left, upward. One pure
  function each way in the kit, tested with a second screen above, below and left of the first.
- Swift: `native/Kit/Sources/NibtreeKit/Rules/WindowSession.swift` (`WindowStart`, `StartStep`, the title), a command
  file `Commands/CoreClient+Windows.swift`, and `native/App/Sources/NibtreeScreens/WindowController.swift` (all windows
  by label: open, focus, restore, close, quit). `AppDelegate` keeps the menu and passes on. Labels are never used twice.
- A window's title is its workspace's name, else `AppInfo.name`; AppKit lists the windows by it in the Window menu
  (`NSApplication.windowsMenu`).
- Opening a folder asks for its owner first and brings that window to the front (also out of the Dock). A window writes
  `lastSession` through its `SettingsStore` when it opens a folder and when it closes one, as `rememberSession` does. A
  window without folders of its own opens the folder of the command line, else `SessionSteps`.
- Menus and keys as in `src/lib/menu/menuSpec.ts`: New Window (Shift+Cmd+N), Open Folder in New Window..., Close Window
  (Shift+Cmd+W). Cmd+W keeps closing the window until there are tabs (part 16). The rest comes in part 9.
- **Fonts and a second window.** `NTypography.use` sets the fonts of the whole program, and `followSettings` in
  `MainWindow.init` applies the defaults before the settings are read. With one window that is harmless; a new window
  would give every open one the default font for a moment. Apply nothing of a store that was not read yet, and test it
  with two windows and a font size of 16.
- Quit saves the settings of every window, together within the 2 seconds one has now, then the session, then ends the
  core. A window that is closed while it still opens a folder must not come back into the book.
- Closing asks one place whether it may (`WindowController.mayClose`), which says yes for now: parts 16, 17 and 49 have
  reasons to ask. "Quitting with an operation running" is only checked for what exists, a folder being opened.
- Settings start empty (Q5): the owner was told and has not said otherwise.
- No new scene is needed. Job A's window tests are the proof: two windows, restore, a place off the screen, the owner.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Add native calls for the window book in `src-tauri/src/native.rs`: add, set shown, owner, focus, bounds, close,
   quit. Do not change `windows.rs` itself.
3. Write the AppKit side: `WindowController`, cascade, bounds, last window closes the app, quit with every window
   kept.
4. Release a closed window's watchers, terminals and searches.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: Rust: the native window calls. Swift: `WindowSessionTests` with the cases of `windowSession.test.ts`; open,
  close and restore through the real core.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A saved window on a screen that
  is gone; A saved folder that no longer exists; Opening a folder inside one that is open elsewhere; Quitting with an
  operation running.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Two windows, quit, start again.
- Do not tick README Status: the advisor does after the merge.
