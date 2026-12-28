# Part 27 results: Navigation Bar, Back and Forward

The path over a file is the Navigation Bar, with a list for each folder, and Back and Forward go through the places
someone was at.

## Check list

"Linux" is a test in job K (the kit). "App" is the native app on the laptop, on the messy demo in a home of its own,
through its MCP server. "Picture" is one drawn on the laptop.

Back and Forward:

- [x] Ctrl+- and Ctrl+Shift+-, and the arrows of the header, which are grey with nowhere to go: app, picture.
- [ ] The side buttons of a mouse: not checked, the tools have none. They do what the keys do (`sendEvent`).
- [x] After a jump far away, after Cmd+P with a line, across two groups, across a closed tab, to a deleted file, which
  is passed over: app, Linux.
- [x] A small move refines a place, a new place forgets what was ahead, 50 places: Linux.
- [x] A file that got shorter: its last line, and Forward still goes on: app, Linux.
- [x] Nothing left: "Nothing left to go back to" with "Those places no longer exist.": app, picture, Linux.
- [x] Not over a popup or the bar: app. Another folder begins empty: Linux.
- [x] The key again while a step is under way does nothing: Linux.

Navigation Bar:

- [x] Cmd+Up in the editor, from the Files panel and without a tab: app. In the find bar it moves the caret: app.
- [x] A click on a crumb, on another one, on the open one, on a row: app. A press elsewhere closes it: app. [ ] That the
  press then does what it does on the text: not checked, the tool's click does not reach a text under a popup.
- [x] Down, Up past both ends, Page keys, Home, End, Ctrl+N, Right, Left, Return, Cmd+Return to the other group, Escape
  twice: app.
- [x] Typing filters; "Search everywhere for ..." opens Search Everywhere on Files with the text, and Escape there gives
  the keyboard back to the editor: app.
- [x] The toolbar at the top, at the bottom (the list opens upward) and hidden (it floats): app, pictures. The switch
  Breadcrumbs: Linux.
- [x] A folder of 5,200 files, an empty one, one that cannot be read ("Permission denied (os error 13)"), names in
  Arabic, with an emoji and with two spellings of an accent: app.
- [x] 14 folders deep in 960 by 600 points: picture. Light and dark: pictures.
- [x] Double Shift, Cmd+P and Cmd+E do nothing while it is open: app.
- [ ] Several workspace folders: only Linux. An input method, VoiceOver: not checked.

## Going back closes, saves and reads nothing

| How it was tried | What was seen |
|---|---|
| Linux: Back and Forward over two loaded files, one with edits | no `read_worktree_file` and no `write_worktree_file`; the same tabs, texts and dot |
| App: the hash and the time of change of every file of the folder, before and after Back and Forward | all the same |
| App: Back from and to a file with edits | its edits stay, only its tab shows |
| Linux: Back to a closed file while a preview tab shows | the preview tab becomes one that stays, and the file opens beside it |

What is not the step's doing: a tab that was closed or sleeps is read when it shows, a file that another app changed is
looked at again, and the settings Auto save on "when the editor is left" and Tab limit do what they do for a click on a
tab too.

## Keys typed while something opens or closes

`test_key` can now send keys that follow in the same moment (`then`), before the app does anything.

| Keys, all at once | Result |
|---|---|
| Cmd+Up, "c.t", Return | c.txt opened; no file has edits |
| Cmd+Up, then Escape, "qw" | the letters went nowhere; no file has edits |
| "b.t", Return, "qw" | b.txt opened; no file has edits |
| "qq", Return on "Search everywhere", "xy" | "xy" is in the field of Search Everywhere |
| Ctrl+-, "xyz" | they are in the file it went to, none in the one that was left |
| Ctrl+- to a closed file of almost 4 MB, "xyz" | the same, after it loaded |
| The same, then a click on another tab, "qqq" | all three in the clicked tab's file, none in the big one or the one that was left |
| The same, then a press in the Files panel, "qqq" | in no file |
| A click on another tab, "qqq" | in that tab's file |
| Ctrl+- to the big file, Cmd+W | the tab closed at once |

They wait in `EarlyKeys` (in the kit) until the list is drawn, its folder is read, the step is done, or the text of the
tab that was clicked is on the screen, and in `NFieldWait` in the library until a field has the keyboard. After a pick
the field that goes takes them. If a view under an open list has the keyboard by mistake, the field takes it back first
(test in job L).

Nobody waits for what they left (`EarlyKeysTests`, Linux, with a read that the test holds back):

- A press in the window, another tab or group on the screen, or the keyboard in another view ends the waiting at once.
  What was held is dropped, and what comes next is not held. The step ends too, also while the disk has not answered, so
  a file that comes late moves no tab, caret or keyboard.
- After 20 s nothing more is held for the same step or read. The tab of the file says that it loads; when it comes, the
  caret and the keyboard stay as they are, and so do the places.
- Held are only keys that type or move, and these commands: Cut, Copy, Paste, Undo, Redo, Delete, Select All, Save, Save
  All, Revert File, Find and what belongs to it, and the Code menu. They act on a text, and are for the file on its way.
  All others go on at once, such as Close Tab, Quit, Go to File and Next Tab.
- Not tried in the app: a disk that hangs. The demo has none.

## What I saw in the pictures (D21)

- `navigation-bar-messy`, light and dark: the crumbs cut to a letter or two with the folder of the file marked, the
  file bold at the end, Copy Path at its place, and the list inside the window with the long name cut by an ellipsis.
- `editor-file`, light and dark, after the size was repaired: the path is as small as the pill "Modified" beside it.
- `shell-narrow`: the bar over the empty editor with the repository in blue, "Navigation Bar" and its keys in the list.
- The running app: the list right under its crumb, folders with an arrow, repositories with their icon; at the bottom it
  opens upward; floating it lies over the tab strip, 6 and 8 points from the corner; the toast "Nothing left to go back
  to".
- Not compared with pictures of the current app side by side: job P does that on a Mac.

## Done

- The kit: `NavPlace`, `NavHistory`, `NavigationStore`; `NavTrail`, `NavEntry`, `NavListing`, `NavigationBar`. Places of
  commits and of files in Changes are there for parts 28, 33 and 35: record them with `NavigationStore.record`, and show
  them in `showOther`.
- The app: `NavigationCrumbs`, `EarlyKeys`, the buttons of the header, the three commands.
- The library: G17, see `library-gaps.md`; `NCrumbPopup` waits for its field and has `onleave` and `returningKeyboard`.
- `get_app_state` and `close_dialog` know the bar. The scene `navigation-bar-messy`, and `openPopup` with
  `navigationBar`.

## Repaired

- Letters typed right after Ctrl+- went into the file that was left: the step began a turn later (seen in the app).
- A long path did not shorten in the toolbar and pushed Copy Path out of it. The bar lost its mark for rows behind the
  views for VoiceOver (older than this part, seen in the picture). New match scenario `breadcrumbs-toolbar-narrow`.
- The path in a file's toolbar was 13 points and not 12 (found by the new match scenario on macOS). The bars `file`,
  `compact`, `strip` and `dialog-footer` hand their text size down now, as the web's do, and the crumbs take it. A link
  or a popup row in such a bar takes it too, as on the web; no match scenario has one.
- A file that another app made shorter while it was hidden showed line 1 instead of its last one: opening at a line now
  waits until it was looked at.
- The crumb list put the caret at the end before its field had the keyboard, which moved the caret of the editor.

## Decisions

- A tab that comes to the screen gets the keyboard for its text, if a text had it. In the current app nobody has it after
  a click on a tab, and in this one the hidden text got letters until the screen was drawn (seen in the app).
- Back to a closed file keeps the preview tab open, as one that stays. In the current app the file takes its place, which
  closes that tab.
- A rename in the app keeps the places of the file. In the current app they are gone.
- A folder added to the workspace keeps the places; another workspace empties them.
- While a folder is read the rows before stay, but nothing of them can be picked. The current app can pick them.
- The menu bar has no items for Back and Forward, as in the current app: only the keys, the buttons and the palette.

## Labels and keys compared with the current app's source

"Type to search", "Search everywhere for "..."", "Only the first 5000 entries are shown"; Cmd+Up, Ctrl+-, Ctrl+Shift+-.

## By hand

- Click through folders in the list, open a file, then go back with the mouse's side button.
- A press on the text while a list is open: the caret goes there. A click on a row of a list that scrolls.
- Hold a folder on a slow disk open; an input method in the field; VoiceOver on the crumbs and rows.

## Not checked yet, only macOS can

- Job A: `NavigationTests`, `MenuBarTests` and the app with warnings as errors on CI's Xcode.
- Job L: the new tests of `CrumbPopupTests`, `BreadcrumbsTests` and `ToolbarTests`, `CommandPaletteTests` after `NFieldWait` was taken out of its watch, the
  story of `Breadcrumbs`, and the match of `Breadcrumbs`, `CrumbPopup` and `CommandPalette`.
- The pictures beside the current app's by numbers: job P.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52160148181 | 9c6319ef | F, W | passed |
| 52160148195 | 9c6319ef | K | 4 of 867 tests failed: the list of working commands lacked the three new ones; a wrong expectation of mine; Back took the place of the preview tab, which is repaired; and `RealMcpTests` "a port that something else has", which this part does not touch |
| 52160148195 | 9c6319ef | S | the new scene looked for a text box, and the web's list has a combo box |

| 52210119644 | e5dccf83 | K, S | passed |
| 52210119644 | e5dccf83 | L | 27 of 28 match; `breadcrumbs-toolbar-narrow` 94.06 %, its words were too large: repaired |

The run of the last commit is on the pull request, #304.
