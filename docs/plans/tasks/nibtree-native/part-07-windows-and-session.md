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

To be written just before this part starts.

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
