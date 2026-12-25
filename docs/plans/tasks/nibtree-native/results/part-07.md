# Part 7 results: windows, titles and the session

## Check list

"Rust" is a test of the window calls (`src-tauri/native/src/tests/windows.rs`, job R), "rule" a kit test of a pure rule,
"fake" one against a core the test plays, "real" one on the Rust core (all in job K, on Linux). "Window" is a test with
real windows in job A, which runs on macOS only and which this part did not wait for.

- [x] Two windows, quit, start again: both come back, each with its folder and place: Rust; the plan read by Swift:
  real.
- [x] The last window closed comes back at the next start: Rust, real.
- [x] One of two windows closed: only the other comes back: Rust, real.
- [x] Every window open at Quit comes back, and nothing is saved after Quit: Rust.
- [x] A window that closes while it opens a folder stays closed: Rust, and in the window itself: fake.
- [x] A folder that is open elsewhere brings that window to the front, also by another spelling: Rust, real.
- [x] The same folder asked for twice at once gets one window: Rust.
- [x] A folder inside one that is open elsewhere opens in its own window: Rust, and on the messy demo: real.
- [x] A saved window on a screen that is gone comes back in the middle, with its size: Rust, real.
- [x] A saved folder that is gone is told in a banner, and the next start shows an empty window: fake, real.
- [x] Screens above, below and left of the first one: rule, both ways.
- [x] The folder on the command line opens alone; "Reopen windows on start" off opens only the last folder: Rust, rule.
- [x] A new empty window, and titles: the folder's name, else the app's, also with letters outside ASCII: rule, fake.
- [x] Two folders asked for quickly: the last one opens: fake.
- [x] Quitting while a folder opens: the window comes back with the folder it was made for: Rust.
- [x] The windows themselves: made in their places, shown, focused, closed, and an end in time without a core: window.
- [x] A window that still reads its settings leaves the fonts of the others alone (two windows, size 16): window.
- [ ] A window that comes out of the Dock, a second screen, full screen, Quit from the Dock: not checked, by hand.
- [ ] The Window menu lists the windows; Shift+Cmd+N, Shift+Cmd+W and the folder dialog: not checked, by hand.
- [ ] Quitting with a git operation running: not checked, there is none before part 28.
- [ ] Many windows: not checked. The core reads at most 20 from the file.

## Done

- `src-tauri/src/native/windows.rs`: eight calls around the window book, answered by the bridge only.
- `native/Kit`: `WindowStart`, `StartStep`, `WindowTitle`, `WindowPlaces`, `CoreClient+Windows`, and `WindowOpener`.
  That
  one opens folders for a window: it asks for the owner, writes the last session and tells the core and the title.
- `native/App`: `WindowController` holds all windows; `AppDelegate` keeps the menu and the end of the app.
- Menu: New Window (Shift+Cmd+N), Open Folder in New Window..., Close Window (Shift+Cmd+W), as in `menuSpec.ts`. The
  three
  labels and the two keys were compared with its source; Cmd+W still closes the window (part 16).

## What moved in `src-tauri`

`publish`, `save_session`, `write_session`, what `on_quit` does, the reading of the saved windows and the check of their
place went from `commands/window/desktop.rs` to `commands/window.rs`, and take the state instead of the Tauri app. Their
lines are the same, so the current app behaves as before; its own tests of `windows.rs` did not change.

## Differences from the current app

- The place of the first window is in the book from the start. There it is only after the window moved, so one that is
  never moved is saved without a place when macOS sends no event for it.
- The window that asks for a folder says so in a banner when a new window cannot be opened. Toasts come in part 12.
- AppKit's own window tabs are off: their bar would lie over the header.

## Left

- Part 8: a window opens only the first folder of a saved window with several, and the folders of a workspace file
  without
  the file. `WindowOpener.closeFolder` is there, but no menu item calls it. Recent folders are not written yet.
- Parts 16, 17 and 49: reasons not to close go into `WindowController.mayClose`.
- **First for part 8:** on macOS the kit's tests once stood still as the core started (`part-06.md`, "macOS run"). If
  job A of this part does it too, its log has the stacks of all threads.
- Read jobs A, P and RM of this part on macOS, and the pictures of `theme-other` and `fonts-other`, which part 6 owes.

## CI

`native.yml`: "Build and test the kit" and "Tests" of job A end after 15 minutes each, and the steps after them still
run. The first one prints the stacks of its threads after 5 minutes.

## Decisions

- `WindowOpener` is in the kit, not in the window, so that Linux tests the order of things.
- A window that could not open its folder tells the core that it is empty, as the current app does.

## By hand

- Open two windows with two folders, move them, quit with Cmd+Q, start again: both are where they were.
- Close one, then the other: only the last one comes back.
- Put a window into the Dock, then open its folder from another window: it comes out.
- Unplug a second screen with a window on it, then start: that window is in the middle of the first one.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51826029096 | first push, draft | R | passed on Linux and Windows, with the 7 tests of the window calls |
| 51826029096 | first push, draft | K | failed: four tests did not use the new answer of `WorkspaceStore.open` |
| 51827386428 | second push, draft | K, R on Linux | passed: 145 kit tests |
| 51826029017 | first push, draft | F, W | passed |
| 51828882554 | third push, ready | K, R on Linux and Windows | passed |
| 51828882554 | third push, ready | A, RM, P | cancelled: GitHub had no macOS runner |
| 51832739423 | last push, ready | A, RM, P | passed (read in part 8) |

**macOS run, read in part 8.** Job A: 146 kit tests, 13 window tests, all 16 pictures, and the packed app: signature
valid, `--check` says ok, and it counts the changes of the messy demo's 11 repositories as `git status` does. RM: the
Rust tests and clippy passed. P: every scene is between 91.11% (`changes-messy-small`, dark) and 98.67%
(`no-repository`, dark); `theme-other` and `fonts-other` are described in `part-06.md`. Of the others only
`changes-messy-small` was looked at, dark: nothing differs that is not in its `missing`.

After them only this file, `part-06.md` and `native.yml` changed. The runs of the last commit, and
macOS, are on pull request 280.
