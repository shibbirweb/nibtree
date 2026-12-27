# Part 26: Find in Files, symbols and replace in files

## Goal

The Text, Classes and Symbols tabs, results as they stream in, and Replace in Files with its preview.

Features finished here: `search-everywhere`, `recent-files`, `find-replace`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-25.md`.
- What it must do, in `docs/wiki/`: `usage/Search-Everywhere.md`, `developer/How-Search-Everywhere-Works.md`,
  `usage/Recent-Files.md`, `developer/How-Recent-Files-Work.md`, `usage/Find-and-Replace.md`,
  `developer/How-Find-and-Replace-Works.md`.
- `src/lib/search/FileSearch.svelte`, `searchQueries.svelte.ts`, `textSearchModel.ts`, `symbolSearchModel.ts`,
  `searchReplace.svelte.ts`, `replaceModel.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `text_search`, `text_search_cancel`, `symbol_search_open`, `symbol_search_query`,
  `document_symbols`, `replace_in_files`, `replace_in_files_cancel`.
- Components it is made of: `NCommandPalette`, `NVirtualList`, `NCheckbox`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

**Left by part 25, do it first**: with Auto save on "when the editor is left", a leave while the save before is still
running saves nothing, and nothing asks again (`FileStore.autoSave`, `AutoSave.isAllowed` with `isSaving`). The text
stays unsaved until the next leave. Remember that it was asked, and ask once more when that save has ended, with every
check again (conflict, changed outside, closed). A save that failed does not ask again. The same for the delay when it
runs out during a save by Cmd+S. Test it with a core that holds the first save back: `AutoSaveStoreTests` "saves when
another tab shows" fails now and then because of it. The current app has the same (`fileSave.svelte.ts`): add it to
the likely web bugs in `library-gaps.md`.

Read 2026-12-27, while part 23 was tested. Part 25 builds the two popups this part fills, so read its results first.
**Order**: the rules (1), symbols (2), Text (3), Replace in Files (4), tools and scenes (5). After 3 is a clean stop:
if the session is over half full there, end with everything pushed, `editReplaceInFiles` still in `WaitingCommands`,
and name what is left.

**1. The rules**, pure and in the kit, each with the web's tests: `textSearchModel.ts`, `symbolSearchModel.ts`,
`replaceModel.ts`, and what part 25 left out of `searchTabs.ts`, `searchTexts.ts`, `popupRows.ts` and
`quickOpenModel.ts` ("@", "#", `outlineRows`, the help rows of both).

- **Two ways to count letters.** A symbol's `indices` and `containerIndices` count code points, a line's `ranges` and
  every `column` count UTF-16 units. `searchable` counts code points: one emoji is one, "é" of two parts is two.
- `line` and `column` are from 1. The core trims a long line to 240 letters around its first match, but `column` is that
  of the whole line: go to `column`, never to a place found in `text`.
- `nextSearchId` grows across starts of the app (`Date.now() * 1000`), as the core ignores a number lower than the last.
  Text searches, replaces and their cancels take theirs from this one counter.
- A line with many matches has 32 ranges at most, a search 2000 lines in 300 files. The words for that are in
  `textStatus`; "matches" there are lines, while the question before a replace counts real matches. Keep both as is.
- A batch brings each file once. Look a path up by `PathKey` and not as a Swift string: two spellings are two files.

**2. Symbols.** Tabs Classes and Symbols, both also in All, and in Quick Open "#" (workspace) and "@" (this editor).

- `symbol_search_open` is called the first time a tab needs it, not with the popup. Its stream needs `staysOpen: true`,
  as that of the files. There is no close of its own: `file_search_close` ends both. While it grows ask again on each
  message and every 250 ms.
- All asks three times (files, classes, members), each with its own number, so that a slow one holds nobody up.
- The core gives up on a question when a newer one is there and answers it with nothing, marked as done; two calls may
  reach it in the other order, and then the last one is empty. `FileSearch` asks one after the other for that (part
  25): do the same for symbols, for each of the two kinds, and check how `text_search` treats its numbers.
- Whatever opens a file goes through `FilesInEditor.open`, which asks `WindowKeyboard` before it takes the keyboard.
- "@" sends the editor's text **with what is not saved** to `document_symbols`, once per popup, and not above 8 MB
  (`MAX_OUTLINE_CHARS`). Take the text from the store as the save does, off the main thread where it can be. The rows
  keep the file's order and depth without a query, and are sorted by score with one. A place is clamped to the text.
- A symbol behind a fold: going there opens the fold (part 23 does it in `select`). Test it once in the app.
- `NSymbolBadge` has the letter and the color; its label is what VoiceOver reads.

**3. Text.** `text_search` answers when the search is over and its batches come before that, so here the stream ends
with the reply: no `staysOpen`.

- A new letter, option or tab starts another search or stops this one. A batch of an older number is dropped. The rows
  before stay until the first batch of the new search, also when that batch is empty and `done`.
- `text_search_cancel` when the query gets too short and on leaving the tab. Closing the popup needs none:
  `file_search_close` stops a text search too (`close` in `file_search.rs`), but not a replace.
- Up to 2300 rows, added many times a second: put new rows at the end, do not build all again. The highlighted row stays
  the same row while others arrive. Measure 2000 matches coming in while the pointer moves over the list.
- A bad regular expression is a status in the warning color and no toast. `textStatus` gives the words.
- Option+C, Option+W and Option+X switch the options and type nothing: match the key's code, as Option changes letters.
  `NSearchToggles` draws them. They are not saved, and part 24's find bar has its own.
- Enter on a line opens the file there, Shift or Cmd as a preview tab. A file's heading is skipped by the keys.

**4. Replace in Files.** This writes into the user's files, cannot be undone here, and is reviewed line by line.

- The way is: count (`preview: true`), the question of `replaceConfirm` as a dangerous one, then write
  (`preview: false`). Never write without a count of the same query, options, replacement and files before it. These
  four are taken once, when the button is pressed: what is typed during the question changes nothing of it.
- **Unsaved files are never written.** The core skips those of `skipPaths` and compares them letter by letter, so:
  - Give the dirty files of **all** windows, not only of this one. The web sends its own window's only.
  - Ask again right before writing, as the web does: a file may have become dirty during the question.
  - Give the paths as the core spells them. A file opened by another spelling, or through a linked folder, would not be
    skipped. Test both. If one is written, the core needs the repair, in `replace.rs` with a test, and not the app.
  - A file that is dirty and waits to be saved right now counts as dirty until the save has ended.
- `filePaths` is nil for Replace All and one path for a file's own button. An empty list means **no file**, nil means
  **every file**: a mistake there writes everything. Make it an enum in the kit, with a test of what is sent.
- An empty replacement deletes the matches; the question says so. Do not trim the field: spaces are a replacement.
- With regular expressions `$1`, `$&`, `$$` and `\n` mean something, without them nothing. The core does it.
- Stop while counting drops the count and asks nothing. Stop while writing keeps what is written, and the toast says how
  many. Closing the popup stops a count and never a write: its toast comes anyway, so the store must live longer than
  the popup. A window that closes meanwhile must not crash it.
- An answer that failed to come is not "nothing replaced": say that it failed, search again and tell
  `filesWritten` nothing.
- Afterwards `filesWritten` for what was written, then search again. Open and clean editors read the new text through
  the watcher, as for any change on disk, in both groups and in all windows; caret, scroll and folds stay. Undo in
  such an editor must not bring the old text back into the file without a warning: look what the web does and do the
  same.
- "Changed on disk while replacing" comes from the core as a failed file. Links and read-only files are in `skipped`.
- One replace at a time per window: the button reads Stop while one runs.

**5. Tools and scenes.** `editGoToClass`, `editGoToSymbol`, `editFindInFiles` and `editReplaceInFiles` leave
`WaitingCommands`. `ui_state` gives the tab and the count of rows. The MCP tools for search exist in the core already
(`src-tauri/src/mcp/tools/search.rs`): look that they work in the native app, and that its replace keeps to the unsaved
files of the window too. Scenes: `search-text` (messy demo, a word in many files, one match in a very long line),
`search-symbols`, `search-replace` with the Replace field open. New fixtures go into `scripts/ciAreas.ts`.

**Speed**: the first matches within 100 ms of a letter in 20,000 files, a letter in the field never waits for them, and
nothing runs after the popup is closed.

**Try it for real** with `local-native serve`, messy demo only, never a real folder: a word with thousands of matches,
and close it halfway; a match in a line of 10,000 letters; Arabic text and an emoji before the match, where Enter must
put the caret right; a bad regular expression; replace in one file, then in all, with one file dirty in this window, one
dirty in a second window, one read-only and one link, and compare each file on disk byte by byte with what is expected;
line ends of Windows stay; a file changed from outside between the question and the yes. `trash_paths` and Move to Trash
are never used there: it would be the owner's real Trash.

**Pushing**: a draft until Linux and Windows are green, then ready. View tests in a window, no waiting by the clock,
`checkedScenarios` before a push.

**Left by part 25**: `SearchTab.shown` is the list of tabs, to which the three others go. `SearchTexts.placeholder` says
"Search files by name" for All until it finds classes and symbols too. `QuickOpenMode` has no "@" and "#" yet, which
its help lists by itself. `StorePlayer+Search.swift` plays the core for the tests.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the models and the streams: a new search ends the old one.
3. Build the results with previews, and replace with exclusions.
4. Add the scene `search-text`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `TextSearchModelTests`, `SymbolSearchModelTests`, `ReplaceModelTests`, `SearchTextsTests`, `CountLabelTests`
  from the web tests; a search over the messy demo ends and can be stopped.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Thousands of matches; A match in
  a line of 10,000 characters; Replace in a file with unsaved edits; A file changed between the search and the
  replace.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Replace a word in several files, then undo it in git.
- Do not tick README Status: the advisor does after the merge.
