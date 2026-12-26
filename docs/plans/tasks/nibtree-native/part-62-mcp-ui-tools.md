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

Read 2026-12-27. The second part that moved forward (D20). It brings the tools for what the window can do now, and a
place where each later part adds its own.

**Kit** (`Mcp/`):

- `McpTool`: the definition (name, title, category, words, flags, schema) and its handler side by side, so a tool cannot
  be listed without one. Names, titles, words and schemas are those of `toolDefs.ts`, unless a word is wrong for the
  native app; list those in the results. A test reads the definitions of the web from a fixture written by a Bun script,
  as the menu cases are, and names each difference.
- `McpArguments`: `args.ts` with the same messages. Numbers come as doubles: `3.0` is an integer, `3.5` is not.
- `McpBridge`, one per window: hears `mcp-ui-request` `{ requestId, tool, arguments }` and always answers with
  `mcp_ui_respond` `{ requestId, result: { ok, text, structured, imagePngBase64 } }`, also for an unknown tool, a
  thrown error and a window that closes meanwhile. A request that names no window goes to all: only the first window
  acts on it. A tool that takes long must not block the next one, and nothing may be answered twice.
- Tools are registered once for the app, by `McpServer` of part 61, before the server starts.

**Now** (17): `get_app_state`, `list_menu_commands`, `run_menu_command`, `show_panel`, `close_dialog`,
`set_active_repository`, `open_file`, `close_tab`, `get_editor_text`, `get_editor_selection`, `save_file`,
`create_file`, `create_folder`, `rename_path`, `copy_paths`, `move_paths`, `trash_paths`.

- `get_app_state` has the web's fields. What does not exist yet is left out, not made up; the results say which part
  adds each.
- `show_panel` offers only the panels that show something now. `run_menu_command` refuses a waiting command with "is not
  available right now", and it runs through `CommandRunner`, the same way as the menu.
- `open_file` returns after the editor shows the text and the cursor is on the line, not after the tab was made. It must
  not say `opened` when the file is missing, binary or too large: say what the tab shows.
- `close_tab` with unsaved text asks the user and returns at once, as on the web. The file tools go through
  `FilesStore`, so open tabs follow and unsaved text is refused. **No tool may lose a text**: the advisor reads these
  line by line.
- Paths: inside an open folder only, after links are resolved, through `WorkspacePaths`. `..`, a link that leads out,
  and the folder itself for rename, move and trash are refused.

**Later, written as "Add the MCP tool ..." into the Steps of those part files, in this pull request**: `open_settings`
(52), `set_markdown_mode` (54), `show_commit` (36), `show_changes_diff` (31), the script tools (51), the terminal tools
(49), `get_ui_performance` and `scroll_view` (65), and the panels of `show_panel` with the part that brings each.
Left out for good: `inspect_elements`, `inspect_layout`, `trace_scrolls`; they look into a web page.

**For tests only** (`#if DEBUG`, so no released app has them; a test checks that a release build does not list them):

- `test_type` `{ text }`: types into whatever has the keyboard in that window, through `insertText`, so undo, dirty
  state and auto save behave as with a person.
- `test_key` `{ key, modifiers }` and `test_click` `{ x, y, clicks, button }` (points from the top left of the window):
  an `NSEvent` made for this window and given to `window.sendEvent`. **Never `CGEvent`, never a global event**: a click
  once landed in the owner's browser.
- They say what had the keyboard before and after.

**Tests**: `McpArgsTests`, `ToolDefsTests`, `FileToolsTests`, `MenuCommandsTests` from the web tests, on Linux. Each
kept tool once over HTTP: what needs no AppKit on Linux with the real core, the rest in the App tests on macOS.

**Try it for real**, on the messy demo with all tools on. `local-native` has the commands (read its head):

- `build WORKTREE`, `serve WORKTREE`, `cli WORKTREE call TOOL name=value`, `cli WORKTREE screenshot FILE`,
  `stop WORKTREE`, and `clean WORKTREE` at the end. The app gets a new home each time, port 48741, and stays behind all
  windows. Tried by the advisor with part 61: tools, commits, refusals and pictures work.
- `serve` asks the running app for its tools and starts it again with all of them on. So a tool must be known to
  `cli tools --all` as soon as `cli status` says that the server runs.
- `trash_paths`: check first that a file goes into the Trash of the test home and not into the owner's. If it goes to
  the owner's, try that tool on GitHub only.

At least: open five files, type, split, save, undo, close with unsaved text, rename a file that is
open, trash one demo file, a file with 20,000 lines at line 15,000, and a screenshot after each step that you LOOK at.
What is wrong in the app is a finding: fix it when it is small and of the parts so far, else list it.

`features.md`: `mcp` is finished only with the last of the later tools; say so there.

**Pushing**: in part 61 "ready for review" and the last push came in the same second, and one run cancelled the other,
the one with the macOS jobs. Push first, wait until its run is listed, and mark the pull request ready after that.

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
