# Part 17: Opening, editing and saving files

## Goal

A file opens in `NCodeEditor`, is edited, saved by hand or on its own, follows changes on disk, and unsaved text
survives a restart. New File makes an untitled tab.

Features finished here: `editor`, `new-file-and-unsaved-changes`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-16.md`.
- What it must do, in `docs/wiki/`: `usage/Editor-and-Tabs.md`, `developer/How-the-Editor-Works.md`,
  `usage/New-File-and-Unsaved-Changes.md`, `developer/How-New-Files-and-Unsaved-Changes-Work.md`.
- `src/lib/views/files/FileView.svelte`, `fileEditor.svelte.ts`, `fileSave.svelte.ts`, `watchFile.svelte.ts`,
  `saveQueue.ts`, `UntitledView.svelte`.
- `src/lib/editor/autoSave.ts`, `saveCleanup.ts`, `reloadChange.ts`.
- `src/lib/stores/unsavedText.svelte.ts`, `untitledTabs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NCodeEditor` always gives text back with "\n"; the file's own line ends must be kept by the store.
- `write_worktree_file` takes a raw body: one line of JSON, then the text.
- Commands it uses: `read_worktree_file`, `write_worktree_file`, `watch_open_files`, `unsaved_write`, `unsaved_read`,
  `unsaved_remove`, `unsaved_list`.
- Components it is made of: `NCodeEditor`, `NNotice`, `NEmptyState`, `NBreadcrumbs`, `NToolbar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

Read 2026-12-26 while part 16 ended. Names are fixed; what is inside may change when the compiler says so. The first
rule of this part: **no edit is ever lost, and no file is ever written with something else than what the editor shows.**

- One correction to Known facts: `write_worktree_file` takes plain arguments (`repoPath`, `filePath`, `content`, `eol`)
  and answers the file's new version. `unsaved_write` is the one with a raw body (`RawBody`, `CoreClient`).
- Kit, `Rules/`, each with the cases of its web test: `AutoSave`, `SaveCleanup`, `ReloadChange`, `UntitledTab` (the
  path, the title, the offered file name), `FileToolbar`, `FileSize`. Places count in UTF-16 units, as the text view
  does.
- Kit, `Stores/FileStore` (one for each open file, not for each view, as part 18 shows a file twice): the file's
  details, the text that is on disk as this app knows it, its version and line ends, what is wrong, and whether it is
  read or written now. `FilesInEditor` holds them by path and lets one go when its last tab closes. The text itself is
  held by the text view and asked for; it is not copied on every key.
  - Port `load`, `#reload`, `save`, `#end`, `#cleanUp` and `autoSave` in their order. Asked twice while one runs: a read
    whose answer is old is dropped, a save waits for the one before it and then writes the newest text.
  - Unsaved means different from the disk's text, not "was edited": Undo back to it makes it clean again.
  - After a save, what was typed while it was written is still unsaved.
  - A tab that closes, moves or whose file is renamed during a save: the write ends, and nothing is written to the old
    path afterwards.
- A change outside while there are edits: read what the current app does (`watchFile.svelte.ts` does not reload then,
  and a save writes over it without a word). The plan asks for a question here: before a save, compare the version on
  disk with the one the text came from (`read_worktree_file` with `knownVersion`), and if it is another one ask
  "Overwrite" or "Cancel". Auto save must not write then, and must not ask again and again: show it in the view with
  `NNotice`. Write it down as a difference.
- Reading again: `ReloadChange` replaces only what differs, so the caret, the scroll place and Undo stay. Triggers: the
  repository's status or file version, `watch_open_files` for files that git ignores, coming back to the app. Tell the
  core the open files again whenever they change, and an empty list when the last closes.
- Line ends: the file's own come back at every write. A file with both kinds: look at `Eol::detect`, and say what gets
  lost. No last line break stays so unless the setting says otherwise. A text that is not UTF-8 or has a byte order
  mark: see what `bytes_to_text` does; when a save would change the encoding, say so in the results as an open question.
- `NCodeEditor` gives the whole text back as a `String` after each key, and compares it when it is set. Measure before
  using it as it is: typing in a file of 4000 lines and in one of 1 MB. If a key costs more than a few milliseconds,
  give the library a way to ask for the text and to hear only that it changed. `extensions` reach the text view: use one
  for caret, scroll place and focus, not a second editor.
- Caret and scroll: `TabsStore.positions` after a pause, taken once when the tab opens again. A hidden view measures
  nothing: keep the last place then. Going to another tab and back keeps the caret, the scroll place and Undo.
- Kit, `Stores/UnsavedStore` (`unsavedText.svelte.ts`): writes 500 ms after an edit, and the writes and removals of one
  tab run one after the other, so an old write never brings back a text that was saved. One message for a full disk.
  - Quit, close the window, close the folder, open another one: with Remember unsaved changes everything is written
    first, without a question; without it the question of `confirmLeave`. Fill `WindowController.mayClose`. macOS may
    end the app at log out: answer it "later" until all is written, with a limit.
  - Part 16 left: with Reopen tabs on start off, only tabs with kept text come back (`sessionWithKept`). The saved tabs
    are not to be replaced by fewer ones without a reason; look again at that difference.
  - Kept text of a file that is gone from the disk goes to a new Untitled tab.
  - Kept text of a file that changed on disk since: the text is shown unsaved against the new file, and a save asks.
- Untitled: `UntitledView.svelte`. Save asks for the place with `NSSavePanel` as a sheet of its own window. Inside the
  workspace the tab becomes that file's (`TabStripState.replace`), outside it closes with a message.
- Commands: `fileNewFile`, `fileSave`, `fileSaveAll`, `fileRevert` leave `CommandId.waiting`; `MenuInputs.EditorFile`
  gets what is editable and unsaved. Edit > Undo and Redo belong to the text view that has the keyboard, one history for
  each file. The status bar's line, column, selection, line ends and indent come from the editor (`editorStatus`).
- App, `FileView` in place of `TabContent`'s plain view: the bar (`FileBar.svelte`) with the badges and Copy Path that
  work now; the path as plain crumbs until part 27; change arrows and Blame off until 32 and 34; the Markdown switch
  until 54. Pictures and PDF say that their view comes with part 56. The conflict strip belongs to part 39.
- Languages: `NCodeLanguage` by the file's name for the ten that are there; 19 and 20 bring the others and the map.
- Tests write only in folders that they make. A test with a real core for each of: Windows line ends without a last line
  break, a file without write permission (the message, and the text stays unsaved), a file deleted while it is open and
  then saved, a name with a decomposed "é", a write outside between two saves.
- Scenes, both apps: `editor-file`, `editor-changed`, `editor-untitled`, `editor-binary`. Text at rest, no caret that
  blinks.
- Speed and memory, on the runner: opening a file of 4000 lines, one key in it, and the app's memory with it open, next
  to the current app's numbers in `measurements.md` if they are there. Say what was measured and what was not.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the save rules: queue, clean up on save, auto save, encoding and line ends.
3. Build the file view and the untitled view, with the reload notice.
4. Port hot exit: unsaved text kept, listed and restored.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `AutoSaveTests`, `SaveCleanupTests`, `ReloadChangeTests`, `SaveQueueTests`, `UntitledTabsTests`,
  `FileToolbarTests` from the web tests.
- Tests: On the messy demo: a file with Windows line ends and no last line break stays that way; a write outside while
  there are edits asks.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Binary, empty, 1 MB and
  4000-line files; A file without write permission; A file deleted while it is open; Quit during a save.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Edit, quit without saving, start again.
- Do not tick README Status: the advisor does after the merge.
