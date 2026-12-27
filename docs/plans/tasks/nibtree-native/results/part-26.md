# Part 26 results: Find in Files, symbols and Replace in Files

Search Everywhere has all five tabs, Quick Open finds symbols, and Replace in Files writes to the disk after a question.

## Check list

"Linux" is a test in job K (the kit). "App" is the native app on the laptop, on the messy demo in a home of its own,
through its MCP server. "Picture" is one drawn on the laptop. "Rust" is a test in job R.

Left by part 25:

- [x] Auto save on "when the editor is left": a leave during a save saves once more after it, not after one that
  failed. The same for the pause that ends during Cmd+S: Linux.

Classes and Symbols:

- [x] Cmd+O and Option+Cmd+O, a part of a name, Return: the caret is at the definition: app.
- [x] "Fold.hid" finds a method of a class: app. All with its parts: app, Linux; the row "more" of symbols: Linux.
- [x] While the index grows the rows grow; typed fast, one question follows the other: Linux.
- [x] "#" in Quick Open: app. [ ] Its Cmd+Return to the side: not checked; it goes the way of the files.
- [x] "@" with unsaved text, without a query and with one: app. [ ] Markdown: not checked in the app.
- [x] A file without symbols, a text that is too large, no file: the words by Linux, not seen in the app.
- [x] A symbol behind a fold: the fold opens: app, picture.

Text:

- [x] Shift+Cmd+F, a word in 9 files, Down and Page Down over the headings, Return: app. Shift+Return: a preview tab:
  app.
- [x] Option+C and Option+X switch and type nothing, also in the Replace field: app. [ ] Option+W, and a click on the
  three: not checked, the same code.
- [x] A bad pattern: "Invalid regular expression: unclosed group", no toast: app.
- [x] 5,000 matches: "Showing the first 2,000 matches in 1 file"; Escape at once after the word closes it: app.
- [x] A match in a line of 10,000 letters: column 7002 of the whole line: app, Linux.
- [x] Arabic text and an emoji before the match: column 18: app, Linux. The line is laid out from the left: picture.
- [x] One letter, no match, another tab during a search, closing during one: Linux.

Replace in Files, see the next section:

- [x] Shift+Cmd+R outside and inside the popup, Escape in the Replace field: app. [ ] The arrow and Tab there: not
  checked in the app.
- [x] `$1`, `$2`, `$&`, `$$` with a pattern, the same letters without one, an empty replacement: app, on the disk.
- [x] Open clean editors read the new text in both windows, and are not unsaved: app. [ ] Two groups: not checked.
- [x] Undo there brings the old text back as an unsaved one, and the file stays: app. The current app's reload goes into
  its Undo too (read in its code).
- [ ] A window that closes while it writes: not checked. The core stops the write between two files then.

For every screen:

- [x] Light and dark, 960 by 600 points, long names and folders: pictures. A question over the popup: app.
- [x] A file that is new or changed while the popup is closed is found: app.
- [ ] Several workspace folders: only Linux. An input method in the fields, VoiceOver: not checked.
- [ ] The pointer over the list while 2,000 rows come in: not measured, the tools have no pointer.

## The rules for unsaved files, and how each was tried

The app, a folder of made files in the demo, "quaxword" to "amber" in all. After it a script compared the hash of every
file with what it had worked out before.

| Rule | How it was tried | On the disk |
|---|---|---|
| Unsaved in this window stays | app: a letter typed in `dirty here.txt` | the same bytes; the question and the toast name it |
| Unsaved in another window stays | app: a second window, a letter in `dirty there.txt`; Linux | the same bytes, named |
| Opened by another spelling | app: `SPELLED.txt` for `Spelled.txt`; Rust | the same bytes, named |
| Opened through a linked folder | app: `linked/ln.txt`, in the other window; Linux, Rust | the same bytes, named |
| Edited while the question is open | app: a letter in the other window, then Yes; Linux | the same bytes, the others replaced |
| Being saved right now | Linux: a write held back, the edit taken back meanwhile | it is on the list until the save ended |
| Read-only, and a link | app; Linux, Rust | the same bytes, and the link is still a link |
| Changed outside while the question is open | app: a new first line; Linux | the new line stays, the word in it is replaced |
| Changed outside while it is written | Rust, older than this part | not written, told as failed |
| No for an answer | app; Linux | nothing written |
| One file by its button | app; Linux: what is sent | only that one |
| Line ends of Windows | app: `amber one\r\ntwo amber amber\r\nthree`; Linux | they stay |
| Stop while writing | app: 6,000 files, stopped at once | "Stopped after replacing 51 matches in 51 files", and 51 are |
| The popup closes while it writes | app: the other 5,949 | all written, told by the toast, no file left behind |

The core compared paths as texts, so a file with unsaved edits was written when its tab had it by another spelling or
through a linked folder. That is repaired in `replace.rs`, for the current app too.

## Speed

Debug build, 20,000 small files more in the demo.

| What | Result |
|---|---|
| A word typed until the search was over (300 of 20,000 files) | done at the first look, about 150 ms later, of which 100 ms are the tool's own wait |
| After the popup closed | 0.0 % of a processor |

The 100 ms until the first matches are not measured closer than that.

## What I saw in the pictures (D21)

- `search-text`: the five tabs, the arrow and the glass before the word, "100 matches in 1 file" and Cc, W and .* after
  it; the file in bold with its folder and count, and under it lines in the font of code with faint numbers at the right
  of their column and a tint behind "value07".
- `search-replace`, 960 by 600: the field "Replace with" as wide as its row, the red Replace All, a Replace button in
  the file's row, the long line cut with an ellipsis.
- `search-symbols`: the blue F, "clamp", "math.ts:1" at the right end, "1 symbol".
- `search-files-messy` and `quick-open` with the new tabs, else as in part 25.
- In the running app: a word in 9 files, All with files and symbols, the question over the popup, the toasts.
- Not compared with pictures of the current app side by side: job P does that on a Mac.

## Done

- The kit: `SymbolRow`, `OutlineRow`, `TextResults`, `ReplaceWords`, `SearchPopupRow`, `SearchTexts`, `SearchTab`, and
  the stores `SymbolSearch`, `TextSearch`, `ReplaceInFiles`, `EditorOutline`. `QuestionLine` is the rule "one question
  after the other" taken out of `FileSearch`, and `IndexCalls` the order of opening and closing. `PopupSources` holds
  them for a window.
- The app: `SearchPopup` with its Text parts and `SearchPopupLine`. The four commands work.
- `get_app_state` says the tab, what is typed, the rows and the status of a popup, and the words of a question.
- The library: G42 and G43 in `library-gaps.md`.
- The debug tool `test_window` picks the window that tools act on, and opens a folder in it.
- The scenes `search-text`, `search-symbols` and `search-replace`.

## Repaired

- The Replace field did not fill its row and sat too high, and a line that begins with Arabic was laid out from the
  right (both seen in the pictures).
- A palette in a second window heard the keys of the first one while the app was behind others. With the app in front
  that cannot happen.

## Decisions

- Stop during a write leaves the button on Stop until the core has said how far it came. The current app frees it at
  once, and a second replace could begin meanwhile.
- After a write that failed the search runs again. The current app only says that it failed.
- Before the first answer an empty list says nothing, where the current app may say "No classes match" for a moment.
- The scenes use words that are in one file only: the order of files is that in which the core's threads find them, in
  the current app too.
- Up on the first row stays there, as in the current app's list. `Search-Everywhere.md` says that it wraps around, which
  is not so in either app.
- The MCP tools have no replace, so nothing of it can pass by the unsaved files. `search_text` and `search_symbols`
  answered in the app.

## By hand

- Replace a word in several files of a copy, look at it in Changes, and undo it with git.
- A click on a line and on a file's Replace button in a list that scrolls: the tools' click does not reach those. In a
  short list the button was tried.
- Type with an input method in both fields. VoiceOver on a symbol, a line and the Replace button.

## Not checked yet, only macOS can

- Job A: the new tests of `PopupsTests`, and the app with warnings as errors on CI's Xcode.
- Job L: `CommandPaletteTests`, `HighlightLineTests`, the stories, and the match of `Stack` (new scenario
  `stack-width`), `HighlightText`, `CommandPalette` and `Input`.
- RM: the tests of `replace.rs` on a Mac, where the test of another spelling really tests something.
- The pictures beside the current app's by numbers: job P.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52147460849 | the scenes | F, W | a comment of 211 columns |
| 52147460835 | the scenes | K | a new test lacked `@MainActor` |
| the same | the scenes | R on Linux and Windows, S | passed |
| 52149290400 | the main actor | K | 2 of 832 tests failed: the test waited for the Replace field, which it had not opened |
| 52149290400, 52149290370 | the main actor | F, W, R on Linux and Windows | passed |

The run of the last commit is on the pull request.
