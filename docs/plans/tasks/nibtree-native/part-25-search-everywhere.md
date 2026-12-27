# Part 25: Search Everywhere: files and actions

## Goal

The popup with its tabs, Go to File over the whole workspace, actions, recent files and `:` for a line. Text and
symbols come in part 26.

Features begun or continued, not finished: `search-everywhere` (until part 26), `recent-files` (until part 26).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-24.md`.
- What it must do, in `docs/wiki/`: `usage/Search-Everywhere.md`, `developer/How-Search-Everywhere-Works.md`,
  `usage/Recent-Files.md`, `developer/How-Recent-Files-Work.md`.
- `src/lib/quickOpen/`.
- `src/lib/search/fileSearchModel.ts`, `popupRows.ts`, `searchTabs.ts`, `doubleShift.ts`.
- `src/lib/recentFiles/`, `src/lib/stores/recentFiles.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The first try searched only the active repository, and long names pushed its rows out of the popup. Both are checks
  here.
- Commands it uses: `file_search_open`, `file_search_query`, `file_search_close`.
- Components it is made of: `NCommandPalette`, `NPaletteRow`, `NTabs`, `NHighlightText`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

Read 2026-12-27, while part 23 ran. Parts 23 and 24 change the editor, so read their results first. **Order**: the
rules (1), Recent Files (2), Quick Open (3), Search Everywhere (4), double Shift (5), tools and scenes (6). After 3 is
a clean stop: if the session is over half full there, end with everything pushed and name what is left.

**First, left by part 24** (small): Replace, Replace All and Select All of `NCodeFinder+Moves.swift` say nothing when
their search passes its 2 seconds (`try? result.get()`). Let them show "Too slow" as the count does, with a test. The
find bar is a field in a window like the popups' fields: Cmd+P, double Shift and Cmd+E must work from it too.

There are three popups, not one, and they are never open together: **Quick Open** (Cmd+P, and Shift+Cmd+P with ">"),
**Search Everywhere** (double Shift, Shift+Cmd+O) and **Recent Files** (Cmd+E). `NCommandPalette` draws all three.

**1. The rules**, pure and in the kit, each with the web's tests: `quickOpenModel.ts`, `quickOpenItems.ts`,
`fileSearchModel.ts`, `popupRows.ts`, `searchTabs.ts`, `searchTexts.ts`, `countLabel.ts`, `stores/recentFiles.ts`,
`recentFilesModel.ts`, `recentCommands.ts`, `fuzzy.ts`, and `paletteList` of `registry.ts`.

- **Three ways to count letters.** The core's `indices` and those of `fuzzyMatch` count code points: `unicodeScalars`
  here, never `Character`. `NPaletteItem.ranges` count UTF-16 units. macOS gives names with their accents apart, so "é"
  is two code points and a match can end between them. Test: such a name, an emoji in a folder's name, a flag.
- **Two spellings of one path** are equal Swift strings but two files elsewhere: use `PathKey` and
  `WorkspacePaths.isSame` for "is it in the list already" and for removing, as the tabs do.
- Fuzzy scores: letters are compared one by one in lower case, where "İ" becomes two; keep the web's cut at 256 and 64.
  A Bun script writes what the web gives (score and indices) for some 60 pairs into a fixture, and the order of the
  whole palette with no query and with ten: `localeCompare` is not `<`, and the labels hold ":" and ">". Put the
  fixture and its script into `scripts/ciAreas.ts`.
- `CommandView.all` is there already, with its reasons. `parseGoToLine` is not `LineTarget`: it takes "120:" and
  spaces. One of the two may use the other only if every test of both stays as it is.
- Numbers in words ("1,234 files") as the web writes them in English.

**2. Recent Files** and its list. This keeps something of the user's, so it is reviewed line by line.

- `recentFileLists` leaves `laterKeys` and becomes a value of `WindowState`, read and checked by `parseRecentFiles`.
  The core sorts a file's keys, so "the most recently saved last" is lost in the file: do as `OpenTabs` does (`order`,
  `keepOrder`), or the wrong workspaces go when there are more than 30.
- An entry of another version, or a broken list, must not empty the others. A state file that did not parse is never
  written over (that rule is there; add this key to its test). `SettingsDataTests` line 135 expects the key to pass
  through as it was: it changes to what the web gives for it, by the fixture `state-cases.json`.
- The store follows the tab on screen (`follow()`): to the top when shown, `edited` when it becomes dirty. Only files of
  this workspace; no untitled ones. An unchanged list writes nothing. Restoring the tabs of a session shows one tab and
  not each of them: look that a start does not reorder the list.
- A renamed or moved file: look what the web does with its entry and do the same.
- `recentFiles` off: nothing is followed, the saved lists stay as they are, and Cmd+E shows the toast. Its button opens
  the settings, which are part 52: leave the button out and write that into part 52's file under "Left by others".
- The popup: `rowEnd` with the x, `head` with "Edited only", the footer with its keys, the file icons and git colors of
  the Files panel (`FileTones`, `FileIconStore`), `dirty`. Cmd+E again switches to the edited ones: `onkeydown` hears it
  before the menu does. Delete removes a row only with the caret at the end of the text, Cmd+Backspace only when it is
  empty. The highlight stays at its place after a removal.
- Enter on a file that is gone: it leaves the list, with the web's toast. "Gone" is only what the core answered; a call
  that failed is not a no (`exist` gives nil then).

**3. Quick Open**: files, ">" commands, ":" line and "?" help. "@" and "#" come with part 26: leave them out of the
prefixes until then, also out of the help, and say so in `features.md`.

- **The core**: `file_search_open` answers at once and goes on sending progress, so its stream needs `staysOpen: true`;
  without it the messages end with the reply. Stop reading and call `file_search_close` when the popup closes, also when
  the window closes or its folders change. Every call takes the window's label, as the index belongs to a window. The
  watcher keeps the index right by itself.
- Only the latest answer counts (a number per question). The rows before stay until the next ones are there, or the
  list flickers. While the index grows ask again on each message and every 250 ms, and never when it is done.
- What is open is asked when the popup opens: the editor with its caret, the recent files, the state of the commands as
  if that editor had the keyboard. It is held weakly: a tab closed meanwhile is not kept alive.
- Picking a command: close, give the keyboard back, wait until it is there, then run. A command of the editor runs in
  that editor and not in the popup's field, and with two groups in the right one. Go to File only empties the text.
  Disabled ones are not picked and say why.
- Opening a file at a line: `show(_:at:)` in `McpTools+Editor` does it, with a wait until the text is there. Move it to
  where the popups and the tool both call it; part 27 adds Back and Forward in that one place. A line past the end is
  the last one. A file that is a picture or too large just opens. Cmd+Enter opens it to the side (`openToSide`).
- "cart:42" and Enter before the answer came: the line is read from the text as typed; without a row nothing opens.
- The palette's field puts the caret at its end, which is right here.
- The start screen's and the empty editor's "Go to File" call the same function.

**4. Search Everywhere** with the tabs **All and Files** only. Classes, Symbols and Text come with part 26; a tab that
finds nothing would be a lie. Let the list of tabs be a value, so that part 26 adds three and the rules stay.
`editGoToClass`, `editGoToSymbol`, `editFindInFiles` and `editReplaceInFiles` stay in `WaitingCommands`.

- It draws its own list: `NList` with the palette's `field`, under `results`. Its keys drive the list (G33 in
  `library-gaps.md`). Headings are skipped, "14 more" goes to its tab.
- It starts with the text selected in the editor (one line, up to 200 UTF-16 units), and that text is selected in the
  field. `NCommandPaletteInput` always puts the caret at the end: this needs a prop, with story, scenario and doc.
- Shift+Enter, Cmd+Enter and such clicks open a **preview** tab here, while Cmd+Enter means "to the side" in the other
  two. So it is on the web; keep it.
- Double Shift comes back to the tab it was left on, the keys always open theirs.
- Rows were pushed out of the popup by long names in the first try: names and folders over 80 characters, and a path
  that is wider than the popup, in all three popups. The name keeps its room before the folder does.

**5. Double Shift**: `doubleShift.ts` as it is, with its tests. Shift comes as `flagsChanged`; both Shift keys count,
and a key pressed meanwhile spoils it. Listen with a **local** monitor only (`NSEvent.addLocalMonitorForEvents`),
never a global one: that would ask the user for a permission and hear other apps. It starts anew when the window loses
the keyboard, and belongs to the window with the keyboard. Selecting with Shift and the arrows, or typing "AB" fast,
never opens it. An input method that uses Shift to switch must not open it while it composes.

None of the three opens over a dialog, a question, another popup or the Shortcuts window (`overlayOpen()`), and the
window's own commands wait while one is open (`shortcutsBlocked()`). An editor's completion list closes first.

**6. Tools and scenes.** `ui_state` and `close_dialog` know the popups with the web's words ("quickOpen", "fileSearch",
"recentFiles", see `appState.ts`). `test_type` and `test_key` work in a popup, as keys go through the app's queue. For
double Shift `test_key` needs a key "shift", which posts two `flagsChanged`; it is a tool of debug builds only.

The six commands of this part leave `WaitingCommands`: `editGoToFile`, `editRecentFiles`, `editSearchEverywhere`,
`viewCommandPalette`, `searchFiles`, `commandsClearRecent`.

**Speed**: a popup is on the screen within 100 ms of its key, and a letter's answer within 50 ms in a folder of 20,000
files (make one in the test copy's demos, never a real one). The main thread never waits for the index. After closing
nothing runs, and opening it a hundred times leaves no memory behind.

**Try it for real** with `local-native serve`, messy demo: a file of the nested repository; a name in Arabic, one with
accents, one of 100 characters; two folders in the workspace; type fast and Enter at once; delete a file outside, then
pick it; Cmd+E and Enter back and forth between two files, also in two groups; quit and start again: the list is the
same; two windows of one workspace, and of two; every command of the palette that is on, except the ones that delete.
`trash_paths` and Move to Trash are never used there: it would be the owner's real Trash.

**Pushing**: a draft until Linux and Windows are green, then ready. View tests in a window, no waiting by the clock,
`checkedScenarios` before a push.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the models and the double Shift.
3. Build the popup and Recent Files.
4. Add the scenes `search-files-messy` and `recent-files`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `QuickOpenModelTests`, `QuickOpenItemsTests`, `FileSearchModelTests`, `PopupRowsTests`, `SearchTabsTests`,
  `DoubleShiftTests`, `RecentFilesModelTests`, `FuzzyTests` from the web tests; a file of the nested repository is
  found and opens.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Names over 80 characters; Arrow
  keys past both ends, Page Up and Down; Typing faster than the answers come; No results.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Find files in every repository of the demo.
- Do not tick README Status: the advisor does after the merge.
