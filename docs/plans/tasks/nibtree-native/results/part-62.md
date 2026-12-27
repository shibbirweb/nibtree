# Part 62 results: MCP tools that act on the window

## Check list

"Laptop" is the native app built by `local-native` on 2026-12-27, tried on the messy demo through its MCP server, with a
home of its own and behind all windows. "Kit" is a test on Linux, "server" the one of them that goes over HTTP to the
real core. "Window" is a test of `native/App`, macOS only.

The tools:

- [x] Each of the 17 once through the real server: server, on Linux. `run_menu_command` stops there at the app's door;
  that the command itself runs: laptop.
- [x] Every call is answered, once: an unknown tool, an error, a slow tool beside a quick one, a window that closes:
  kit.
- [x] A call for all windows is answered by the first one only: kit.
- [x] A window that closed: the next call went to the other window: laptop.
- [x] A tool while a question is open: `run_menu_command` and `close_dialog` refuse and name it: laptop, kit.
- [x] Refused: a path outside, one with `..`, one through a link that leads out, that link itself, and a workspace
  folder
  for rename, move and trash: kit, server; most of them on the laptop.
- [x] A missing, a binary and a media file, and a folder: `open_file` says what the tab shows: laptop, kit.
- [ ] A file that is too large: the same code as a binary one, not tried.
- [x] A file of 20,000 lines at line 15,000: the line is in the middle, its colors come a moment later: laptop, looked
  at.
- [x] Names with accents, Japanese and emoji: open, create, rename: laptop.
- [ ] A small window, and several folders in one workspace: not tried with the tools. The kit has two folders.
- [x] Light and dark: laptop, looked at.

No text is lost:

- [x] Closing a tab with unsaved text asks and returns at once; asked twice there is one question; Cancel keeps the
  text: laptop, kit.
- [x] Rename, move and trash refuse unsaved text: rename on the laptop, all three in the kit. Also when the path takes
  another way by a link: rename on the laptop and the server, trash on the server; move has the same check, not tried.
- [x] Someone types into a file while it goes to the Trash: the tab stays with its text: kit. It was closed before.
- [x] A save over a file that changed on disk asks first and returns at once: laptop, looked at, and kit.
- [x] Type, Undo, Redo, split, save: laptop, looked at.
- [x] A renamed file that is open keeps its tab: laptop, kit.
- [x] `trash_paths` with success: server, on Linux only.
- [ ] `trash_paths` on a Mac: not tried. macOS names the owner's `~/.Trash` for a file of the demo, also with the test
  home set (asked with `NSFileManager`, nothing was moved). So nobody should call it in the served app.

The tools for tests, only in a debug build:

- [x] `test_type`, `test_key` (Escape in a dialog), `test_click` in the bar, the editor, a dialog, a double click, a
  right click with its menu, and beside an open menu: laptop. Orca stayed in front all the time.
- [x] A release build does not list them: `check-mcp.sh` in job A.

## What I saw

Pictures of the laptop: the editor at line 15,000, the split, both questions, the menu of the Files panel, the Shortcuts
window and the light theme. Everything is drawn, nothing is blank. No scene is new: this part adds no screen.

## The tools beside the web's

- Kept, with the same words and arguments (15): `list_menu_commands`, `run_menu_command`, `close_dialog`,
  `set_active_repository`, `open_file`, `close_tab`, `get_editor_text`, `get_editor_selection`, `save_file`,
  `create_file`, `create_folder`, `rename_path`, `copy_paths`, `move_paths`, `trash_paths`.
- Other words (2): `show_panel` offers `changes` and `files` only; `get_app_state` does not speak of terminals.
- Later (12), written into the steps of those parts: `show_changes_diff` (31), `show_commit` (36), `list_terminals`,
  `new_terminal`, `send_terminal_text` (49), `list_scripts`, `run_script`, `stop_run` (51), `open_settings` (52),
  `set_markdown_mode` (54), `get_ui_performance`, `scroll_view` (65). The panels: `log` (35), `branches` (37), `shelf`
  (42), `terminal` (49), `scripts`, `run`, `gitConsole` (51), `ai` (58).
- Left out for good (3): `inspect_elements`, `inspect_layout`, `trace_scrolls`: they look into a web page.
- Left out of `get_app_state`: `diffSelection` (31), `terminals` and `bottomPanel` (49), `markdownMode` (54),
  `aiPanelOpen` (58), `aiUsage` (59).

## Decisions

- `open_file` gives the line the cursor is on, the last one for a line past the end; the web gives back what was asked.
- `save_file` returns `asked: true` when the app has to ask about a file that changed on disk. The web does not ask.
- Undo, Redo, Delete and Select All go to the window that the command is for when another one is in front. From the menu
  they go where macOS sends them, as before.
- `test_key` and `test_click` use the app's own event queue and not `window.sendEvent`, as the part said: dialogs and
  menus listen in front of the window. It is still this app only, never `CGEvent`. In the background a window takes its
  first click (`NIBTREE_IN_BACKGROUND=1`), and the editor gets a click itself.
- `NCodePane.show(middle:)` and `isOnScreen` are new in the library, with a test: a jump puts its line in the middle, as
  on the web. Parts 21, 26 and 34 need it too.
- `src/lib/mcp/nativeCases.test.ts` is new under `src/`: only a test, as the one of the menu bar.

## Findings, not fixed

- After Split Right the strip of the left group does not scroll to its own tab when that is out of sight (part 18).
- The core chooses a window by `filePath`, `path`, `folderPath` and `repoPath`. `rename_path`, `copy_paths`,
  `move_paths`, `trash_paths` and `close_tab` have other names, so with two windows they go to the one in front or the
  first one, which refuses paths of the other. The web has the same.
- A shortcut with Cmd from `test_key` does what it does without a window in front, as the app stays behind. Use
  `run_menu_command`.

## Files

- Kit: `Mcp/McpArguments`, `McpSchema`, `McpTool`, `McpTools+Window`, `+Editor`, `+Files`, `McpWindow`, `McpAppState`,
  `McpMenu`, `McpBridge`; `Stores/FilesStore+Tools`, `Rules/RealPath`. A part adds a tool to one of the lists.
- App: `MainWindow+Tools`, `TestTools` (debug), `Presence`, `CommandRunner`.

## Left

- Part 63: the settings sections and the dialog of the tools.
- Run 52033447536 proved on macOS: `toolsOfTheWindow`, `check-mcp.sh` on the packed app without the tools for tests, and
  the library with its test `jumps`. Not checked yet: the clone test after its fix.

## By hand

- Let an agent open a file (`claude mcp add` with the line of `McpConnect.claudeCommand`). Showing a diff comes with
  part 31.

## The clone test that failed on macOS

Run 52033447536, job A: 73 of 74 window tests passed. "a clone that a tool made opens in the window, or beside its
folders" failed: neither clone showed.

- Cause: a window that closes writes its settings and then calls `releaseWindow`, which ends the event streams of its
  label. The new test `toolsOfTheWindow` ends right before, and the window of the next controller has the same label,
  `main`. The late release ended the events of the new window, so `mcp-open-folder` reached nobody.
- Shown on the laptop, with a change to the app that was not committed: a controller opens and closes its window, and a
  second one starts at once. The stream of the new window ended while it was open, and a clone did not show. When the
  second one waited for the first, the stream stayed and the clone opened.
- The window book of the core was right, no session came back, and no question waited.
- Only tests can meet it: in the app the core gives a label once in each run, and `main` only at the start.
- Fixed: `newController` in the tests waits for the windows of the controller before (`finishLeaving`), before a test
  writes its settings. All four tests of windows on the shared core use it. Not run on macOS yet.

Tried in the served app, each clone looked up in `get_app_state`:

- [x] One window, `open: workspace`: it comes beside the folders.
- [x] Two windows, the one that answered closes, a clone at once with `open: window`: the other window shows it.
- [x] The same three seconds later, with `window` and with `workspace`: both show.
- [x] `get_app_state` and `run_menu_command` after such a close: the other window answers.
- [ ] Six clones while their window closes: the core named that window for all of them, so they went with it. A clone
  that ends in the few milliseconds before the core hears of the close is lost the same way. Left as it is: the clone is
  on disk, and the user closed the window it was for.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52030893887 | `d9fc42d5` | K | failed: two new tests expected the wrong order and no window in the core's book |
| 52031343606 | `c815771b` | K, H, S | passed, 678 tests in K; F and W passed too |
| 52033447536 | `e79ce895` | A | 73 of 74 window tests, see above; the library, the match and `check-mcp.sh` passed |

The run of the last push is on the pull request (#296).
