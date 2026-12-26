# Part 17 results: opening, editing and saving files

## Check list

"Kit" is a test of `native/Kit` on a core and a disk that the test plays, "real" one on the real core and disk (both job
K, Linux). "Window" is a test with a real window in `native/App`, "library" one of `ui/swift`, "scene" a picture of the
native app: these three run on macOS only and **have not run yet**, so their lines are open. The current app's side of
the scenes was drawn on Linux (job S) and looked at.

Opening:

- [x] A file opens with its text; a binary, an empty, a 1 MB, a 4000-line, an ignored and a deleted file: real, on the
  messy demo.
- [ ] How they look, light and dark, in a small and a large window: window test and scenes, macOS.
- [ ] A file over 4 MB: only the message is written; no test makes such a file.
- [ ] A picture or a PDF says that its view is not there yet: only that no text is read is tested (kit).
- [ ] Another tab and back: the caret, the scroll place and Undo stay: library and window tests, macOS.
- [x] The place comes back with Reopen Closed Tab: kit. After a restart: kit for the data; by hand.

Editing and saving:

- [x] An edit marks the tab, Undo back to the text on disk takes the mark away: kit.
- [x] Save, Save All, Revert File, and what the menu says of them: kit. The keys: by hand.
- [x] A save asked for while one runs writes the newest text; what was typed meanwhile stays unsaved: kit.
- [x] Windows line ends, a missing last line break and a byte order mark stay, byte by byte: real, on files the test
  makes. The messy demo's `docs/windows-lines.txt` and `docs/no-newline.txt` are opened there, not written.
- [x] The three clean-ups, with the cases of the web tests: kit. That they are one step of Undo: library, macOS.
- [x] Auto save after a pause and when the tab or the window is left, never over a change from outside: kit.
- [x] No write permission: the message, and the text stays unsaved: real. The test does nothing when it runs as root.

The disk:

- [x] A change outside shows at once, and only what differs is replaced: kit and real.
- [ ] The line at the top stays, and a log at its end is followed: window test, macOS.
- [x] A write outside while there are edits asks before a save, also when the watcher said nothing: kit and real.
- [x] Deleted while it is open, without and with edits, then saved: kit and real.
- [x] A file that git ignores is read again when the watcher tells of it: kit.
- [x] A name with "é" as two characters: real.

New File and unsaved text:

- [x] New File, its title and offered name, Save inside and outside the workspace, Revert, Close: kit.
- [x] Unsaved text comes back after its window or folder closed: kit and real.
- [x] A file that changed while no window was open asks before a save, also after one more restart; auto save leaves it
  alone; one that was only written again, or has the kept text already, does not ask: kit, and the first one real.
- [x] A kept text that cannot be read stays, is told and can be tried again; without the list of kept texts a file still
  finds its own: kit.
- [x] With Remember unsaved changes off, closing the folder, opening another and closing the window ask: kit.
- [x] A full disk asks instead of losing the text; leaving during a save waits up to two seconds: kit.
- [ ] Closing a real window with unsaved text: window test, macOS.
- [ ] Quitting and logging out: no test ends the app; by hand.

Every screen:

- [x] Non-ASCII text and names, two spellings of an accent, characters of two units: kit and real.
- [ ] Many tabs with text, two repositories, a small window: not tried beyond the tests above.

Compared with the current app's source: the labels "Revert File", "Unsaved" and "Copy relative path", and the keys
Cmd+S, Option+Cmd+S and Cmd+N, are the same.

## Done

- Kit rules: `TextChange` with `ReloadChange` and `EditorLines`, `AutoSave`, `SaveCleanup`, `UntitledTab`, `FileToolbar`,
  `FileSize`, `IndentStyle`, `FileLanguage`, `EditorPlace`, `FileCrumb`, and `TabSession.withKept`.
- Kit stores: `FileStore` (one for each open file), `UntitledStore`, `UnsavedStore`, `FilesInEditor` with `EditorHost`,
  `OpenEditor`, `SaveQueue`. `EditorText` is what the kit needs of a text view; `TabsStore.Editors` is how the tabs and
  the texts talk. `WorkspaceStore` tells of files that may have changed and asks before the workspace goes.
- App: `FileView`, `FileBar`, `EditorDocument`; New File, Save, Save All and Revert File; the caret, indentation, line
  ends and language in the status bar; closing a window or folder and quitting with unsaved text.
- Library: `NCodeDocument`, a text that outlives its `NCodeEditor` (G37). A key no longer copies the text or counts all
  its lines. `NCodeIndent` for Tab, Shift+Tab and Return. `NToolbar` shortens a long path (the toolbar half of G08).
- Scenes `editor-file`, `editor-changed`, `editor-untitled`, `editor-binary`; steps `newFile` and `editText`.

## Differences from the current app

- A save looks at the disk first. When the file is another one than the edits were made on, it asks "Overwrite" or
  "Cancel", and the view says so with a notice, also after a restart. The current app writes over it without a word.
- An answer to a read that comes after someone typed never takes the place of the edits. There it does.
- A file deleted while it has edits says so over its text, and a save writes it again.
- When a text cannot be kept, because the disk is full for example, leaving asks. There the text is lost.
- A kept text that cannot be read shows "Try Again" in its tab. There the tab opens without it, and the kept text is
  deleted.
- What is typed while an Untitled text is written stays in its tab.
- A hidden tab is read again when it shows, not at once.
- With Reopen tabs on start off, the saved tabs stay as they are; there they are replaced by the unsaved ones.
- Cmd+S in a file without edits does nothing. There it writes the file again and says "Saved".
- A click on the path in the bar does nothing before part 27, one on the indentation nothing before part 52.

## What a save changes besides the edits

- A file with both kinds of line ends is written with the one that more lines have; with as many of each, Windows ones.
- A "\r" alone counts as a line end and is written as one of the others. Both are the same in the current app.
- Text that is not UTF-8 counts as binary and is never written, so a save never changes an encoding.

## Decisions

- The text view lives as long as its tab, not its view. So each open tab that was shown costs a text view and a second
  copy of its text on disk. Part 18 lets hidden tabs sleep, and shows one file twice: a document has one view now.
- `unsaved_write` takes an optional `base`, and the kept file has it: the size and a hash of the text on disk that the
  edits were made on. `savedAt` would miss a change that came before the last key, and take a file that a checkout wrote
  again as it was for a changed one. The current app neither sends nor reads it. A kept file text without one asks.
- When the list of kept texts cannot be read, a file asks for its own as it opens. Untitled tabs cannot be found then:
  their texts stay and come back at a start that reads the list.
- Quitting with Remember unsaved changes off answers macOS "cancel", asks, and ends the app after a yes. While an app is
  ending, its windows may not get the click that answers. So a log out is stopped by that question.
- `removeSettings` of the kit tests leaves the `unsaved` folder: it deleted the texts of tests that ran beside it.

## Left

- Part 18: more groups and sleeping tabs. Part 19 and 20: more languages, in `FileLanguage.Grammar`.
- Part 21: how Tab and the width of a tab character follow the settings while typing was only done for Tab and Return.
- Parts 27, 31 to 34, 39, 52, 54, 56: see `features.md`.

## Speed and memory

Not measured. The library test "a key in a long text, and opening one" prints both times for 4000 and 14000 lines into
the log of job L; it sets no limit. The app's memory with such a file open is not measured by anything yet.

## Fixed after the first review

- An error while a kept text was read counted as "nothing kept": the file opened clean, and that deleted the kept text.
- After a restart the file's version was taken as it was then, so a save wrote over what a pull had brought.

Both were found by reading. Their tests are in `KeptTextsTests` and `RealTextsTests`; they were pushed together with the
fixes, so no run shows them failing before.

## By hand

- Edit a file, quit without saving, start again. The same with an Untitled tab, and with Remember unsaved changes off.
- Log out with unsaved text, with the setting on and off.
- Cmd+N, type, Cmd+S: the dialog, a place in the workspace and one outside of it.
- Edit a file, change it in another editor, come back: the notice, Cmd+S, Cancel, then Overwrite.
- Scroll down in a long file, go to another tab and back, press Cmd+Z.
- Type fast in `src/four-thousand-lines.ts` and in `assets/one-megabyte.txt` of the messy demo.

## Part 16's last macOS run

Run 51976539988 (`a295c1a4`), looked at when this part began and before its last push: Native app, its window tests and
the pictures of both apps passed, so the fix of the fonts' test holds. The Swift library's job waited for a runner at
first and was still running at the second look, without a result yet. Nothing had to be fixed.

## Not checked on macOS yet

- That `ui/swift` and `native/App` compile with this part. They were read once more as the compiler would, no more.
- The library's tests and its match with ui/web, the window tests, the native pictures of the scenes, and the two apps'
  pictures side by side.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51981059962 | first push | F, W | passed |
| 51981060061 | first push | S | passed; three of the eight new pictures looked at |
| 51981060061 to 51983276034 | first pushes | K | three times did not compile, then 3 of 585 tests failed: a wrong test, a list of working commands, and tests that deleted each other's texts |
| 51983816990 | the fix of these | K | passed, 585 tests |
| 51984410984, 51984411439 | `2c23f5fc` | K, S, F, W | passed |
| 51985388115 | `2c23f5fc`, ready | K | passed; its macOS jobs had no runner yet when the review's fixes were pushed, which ends that run |

The run of the last push is on the pull request: it cannot be named in its own commit.
