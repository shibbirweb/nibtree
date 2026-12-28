# Where every feature goes

The 70 features of `docs/wiki/features.json` (read 2026-12-25 at `1cc0235e`):
69 have parts, 1 is left out. Each part updates its rows: State is `open`, `part done` or `done`;
Missing says what the native app does not do yet, or `none`.

| Feature | Parts | State | Missing |
|---|---|---|---|
| `welcome-screen` | 13 | part done | Clone (44), Settings and All settings (52), What's New (63); the keys, the pointer, a dropped folder and Finder were not tried by hand yet |
| `workspaces` | 4, 7, 8, 9, 28 | part done | the dialogs of macOS were not tried by hand yet |
| `files-panel` | 14 | part done | the LFS tag (48); clicks, keys and scrolling were not tried by hand yet |
| `file-operations` | 15 | part done | the menu's items of parts 39, 49 and 57; dragging out to Finder (G36); drags and keys were not tried by hand yet |
| `file-icons` | 14 | part done | the lists of a commit's files (35, 36, 45), Settings (52) |
| `editor` | 16, 17 | part done | the Diff tab (31), change arrows (32, 33), Blame (34), pictures and PDF (56), the click on the indentation (52); typing, dialogs and quitting were not tried by hand yet |
| `tab-strip` | 16 | part done | the menu's items of part 57, the Diff tab (31); drags, keys and clicks were not tried by hand yet |
| `single-tab-title` | 16 | part done | the switch in the settings (52); not tried by hand yet |
| `split-editor` | 18 | part done | the switch in the settings (52), the first group beside the Diff tab and the Log (31, 35); drags of the line, keys and clicks were not tried by hand yet |
| `new-file-and-unsaved-changes` | 17 | part done | the switch in the settings (52); the save dialog, quitting and log out were not tried by hand yet |
| `unload-hidden-tabs` | 18 | part done | the switch in the settings (52), the memory readout (64) and what it saves in the app (66) |
| `code-editing` | 21, 23 | part done | the switches in the settings (52); folding, several carets, the Code menu, Go to Line, closing and matching brackets, indent on input and word completion were tried in the app; input methods, drag of text and the app in front were not |
| `code-appearance` | 19, 20, 22, 23 | part done | colors of all languages, font, marks and carets are there; sticky scroll, the minimap and the strip of marks are there too, whose marks come with parts 24 and 33; missing: the switches in the settings (52); seen in the running app, light and dark, not beside the current one; blinking, gliding and the wheel not tried by hand |
| `markdown` | 54, 55 | open | all |
| `media-preview` | 56 | open | all |
| `search-everywhere` | 25, 26 | part done | all five tabs, "@" and "#" in Quick Open, tried in the running app; missing: picking a file for Compare with (57); an input method, VoiceOver and a click in a list that scrolls were not tried by hand |
| `recent-files` | 25, 26 | part done | the popup, its list in `state.json`, edited files, removing, a file that is gone, tried in the running app; missing: the button Open Settings in the message that it is off (52), Cmd+E in the commit message (29) |
| `navigation-bar` | 27 | part done | the lists, their keys and search, all three places, tried in the running app; missing: the bar over pictures and PDF (56), its switches in the settings (52); an input method, VoiceOver and a press on the text under a list were not tried by hand |
| `find-replace` | 24, 26 | part done | in a file: the bar, patterns, counter, marks, Replace, Replace All, Exclude, Select All Occurrences; Replace in Files with its question, Stop and the files it leaves alone, tried in the running app on the disk; missing: the bar in diffs (31) and the merge tool (40); not tried by hand: an input method in the fields, VoiceOver |
| `changes` | 28, 29 | part done | the commit box, Commit in a row (29); Sync and "..." (30); the branch (38); conflicts (39, 40); submodules (48); Shelve (42); the LFS tag (48); the buttons of a heading and the right click were not tried by hand yet |
| `sign-in-prompts` | 30 | open | all |
| `commit-box-layout` | 29 | open | all |
| `repo-actions` | 30 | open | all |
| `commit-options` | 29 | open | all |
| `gitignore` | 28 | part done | nothing; the submenu in Changes was not opened by hand yet, the one in Files was tried in the running app |
| `diffs` | 31, 32, 56 | open | all |
| `inline-diffs` | 31, 32 | open | all |
| `change-peek` | 33 | open | all |
| `aligned-diffs` | 31, 32 | open | all |
| `staging-view` | 32 | open | all |
| `revert-change` | 32, 33, 36 | open | all |
| `conflicts` | 39 | open | all |
| `merge-tool` | 40, 41 | open | all |
| `blame` | 34 | open | all |
| `log` | 35, 36 | open | all |
| `merge-commits` | 36 | open | all |
| `commit-tabs` | 36 | open | all |
| `branches` | 37 | open | all |
| `branches-popup` | 38 | open | all |
| `remotes` | 30 | open | all |
| `stashes` | 42 | open | all |
| `shelf` | 42 | open | all |
| `git-menu` | 44, 45 | open | all |
| `git-dialogs` | 43, 44 | open | all |
| `interactive-rebase` | 46 | open | all |
| `worktrees` | 47 | open | all |
| `ai-agents` | 58 | open | all |
| `ai-usage` | 59 | open | all |
| `keep-awake` | 59 | open | all |
| `ai-tasks` | 59 | open | all |
| `submodules` | 48 | open | all |
| `git-lfs` | 48 | open | all |
| `github` | 60 | open | all |
| `git-console` | 51 | open | all |
| `navigation` | 27 | part done | files, tried in the running app; places in Changes since part 28; missing: those in the Log (34, 35); the side buttons of a mouse were not tried by hand |
| `terminal` | 49, 50 | open | all |
| `scripts` | 51 | open | all |
| `menus` | 9 | part done | each grey item is brought by its own part (`CommandId.waiting`); the menu bar was not tried on macOS yet |
| `settings` | 52, 53 | open | all |
| `settings-search` | 52, 53 | open | all |
| `color-themes` | 6, 52, 53 | part done | the two lists and Light, Dark, System to pick from (52, 53); the menu's items (9) and the header's button (10) were not tried on macOS yet |
| `activity-bar-positions` | 10 | part done | the Log (35) and the terminal (49) behind their icons, the panels of Branches, Scripts, Files and AI Agents (37, 51, 14, 58), Left sidebar in the settings (52); dragging was not tried on macOS yet |
| `rounded-panels` | 10 | part done | the switch in the settings (52), split editors (18) and the terminal panel (49); not looked at on macOS yet |
| `updates` | 63 | open | all |
| `status-bar` | 12 | part done | a click on the branch (38), sync (30), changes (37) and conflicts (39); caret, indentation, line ends and language (17); auto fetch (30); AI usage and Keep Awake (59); updates (63); memory (64); not run on macOS yet |
| `notifications` | 12 | part done | messages of git work come with the parts that do it (29, 30 and on), whose words are ready; not run on macOS yet |
| `memory` | 64, 66 | open | all |
| `clear-cache` | none | left out | see below |
| `mcp` | 61, 62 | part done | 17 tools of the window work (62); 12 more come with parts 31, 36, 49, 51, 52, 54 and 65, and only the last one ends this; the settings sections and the list of tools (63); an agent was not connected by hand yet |
| `mergetool` | 41 | open | all |

## Left out

- `clear-cache`. Not for the native app: it restarts the web view's process to give memory back, and there is none.
  Memory that stays is a bug for part 66.

## In the current app without a feature entry

- Local History and comparing any two files: part 57.
- Reflog, bisect and Undo of a git action: part 45. Automatic fetch: part 30.
- The browser version's own pieces (`src/lib/browser/`, the menu bar in the page) and the developer tools of the page
  (`src/lib/dev/`, `src/lib/mcp/layoutDebug.ts`): not for the native app.
- Pieces that only serve the web view: the terminal's graphics renderer choice (`gpuStatus.ts`), its text kept over
  Clear Cache (`terminalStash.ts`) and the `run_script` tool: not for the native app.
