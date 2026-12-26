# Part 18 results: split editor and sleeping tabs

## Check list

"Kit" is a test of `native/Kit` on a core and a disk that the test plays (job K, Linux). "Window" is a test with a real
window in `native/App`, "library" one of `ui/swift`, "scene" a picture of the native app: these three run on macOS only
and **have not run yet**, so their lines are open. The current app's side of the scenes was drawn on Linux (job S).

Groups:

- [x] Split Right, Split Down, a split of a split, at most 8 groups; a Git tab or an Untitled text moves: kit.
- [x] Move Tab to Next Group with one, two and more groups, and its name in the tab menu: kit.
- [x] Focus First, Second, Next and Previous Group; Cmd+2 with one group splits: kit. The keys: by hand.
- [x] Close Group, and the last tab of a group: kit. Only edits that no other group shows are asked about.
- [x] The tab limit counts all groups together, and never closes a tab that a group shows: kit.
- [x] The groups come back with the folder, their sizes and the focused one; a broken layout is a row; a group whose
  files are gone is left out: kit.
- [x] Split editor off, with an unsaved text in the second group: one group, no question: kit.
- [x] Open to the Side, also for several files: kit.
- [ ] The line between groups: its ratio is tested (kit); a drag and a double click: by hand.
- [ ] 8 groups in the smallest window, flat and rounded, light and dark: window test and scenes, macOS.
- [ ] The strips of the other groups are dimmed: scenes, macOS.

One text in two groups:

- [x] An edit, the unsaved mark, Undo and one save; an auto save leaves the lines of both carets alone: kit.
- [x] A tab that moves keeps its text, its mark, the caret and the scroll place: kit.
- [x] A change on disk shows in every group: kit.
- [ ] The caret and the line at the top of the other view stay with an edit, Undo and a change on disk: library and
  window tests, macOS.
- [ ] The group with the keyboard is the focused one, also without a click (G14): kit for the rules; window test, macOS.

Sleeping tabs:

- [x] A hidden file goes after its time and comes back at its place, with what is on disk then: kit.
- [x] One with edits, one that a group shows, one being saved and an Untitled text never go: kit.
- [ ] The memory goes: kit for the text the test plays; for the real text view by weak references, macOS.
- [ ] Folds: there are none before part 23.

Every screen:

- [ ] The messy demo: its 4000-line file twice and a file with a Japanese name: window test, macOS.
- [ ] Two repositories in a split, and many tabs in several groups: not tried.

Compared with the current app's source: the labels "Move Tab to Next Group", "Move to Bottom Group" and "Close Group",
and the keys Cmd+\\, Cmd+1 and Cmd+2, are the same.

## Part 17's macOS run

Run 51989680962 (`1a163ed5`): both packages compiled. Two tests failed, both fixed here:

- Library, "the view, the caret and undo are there again in the next editor": **a real bug.** Line 1500 of 4000 stood
  about 4,700 points down, not 24,387. **What this file said about the cause and the fix was wrong; part 19 measured
  it.** The new colors take back the layout, and macOS guesses the places after a gap: that much is so. But a layout
  without gaps, which this part chose, moved the text view itself up by the height of its whole text, and took 0.6 s
  for 4000 lines and 3.8 s for 14,000. `results/part-19.md` has the numbers and what is done now.
- Window, "a window with an unsaved text closes once it is kept": the test. The kept copy is removed a moment after the
  save. It waits for that now, and asks the core that the copy is gone.

It also printed the speed of one editor: 3.0 ms for a key in 4000 lines and 5.6 ms in 14000; 81 and 248 ms to open them.
Its pictures of both apps were drawn too, which the advisor looks at; its Rust job on macOS was dropped once and
waits for another runner.

## Done

- Kit rules: `EditorGroups` in full, `GroupLayout` with `GroupPlaces`, `TabSleep`, `TabLimit` over all groups.
- Kit stores: `TabsStore+Groups`; `OpenEditor` has one `EditorText` and an `EditorPane` for each group;
  `FilesInEditor+Sleep` looks every 30 seconds.
- Library: `NCodeEditorStore` has the text, its colors and its history; `NCodeDocument` is that text for an app, and an
  `NCodePane` a view of it. `NCodeEditor` takes a `pane:`. G14 is closed.
- App: `EditorArea` on `NSplitGrid` with an `NResizeHandle` for each line, the eight commands, the tab menu's items.
- Scenes `split-right`, `split-grid`, `split-small`; the step `split`.

## Differences from the current app

- A file has one Undo history, not one for each view: Cmd+Z takes the last edit back, whichever group made it. It moves
  only the caret of the group it is pressed in.
- A second view of a file begins where the first one is; there it begins at the top.
- When a group closes, or a tab of another group is clicked, the text that shows gets the keyboard. There nothing has
  it.

## Decisions

- An Untitled text is in one group only and moves with a split, as in the current app (`isPseudoTab`). The Code section
  said that it may be in two.
- The menu of several files in the Files panel gets no Open to the Side, as the current app's has none. `openToSide`
  takes several files, all into the same group.
- The library has an undo of its own. With the one of macOS an undo moves the caret of the view that made the edit,
  and a view that closes may take its steps along. Keys join as in CodeMirror: at the same place, within half a
  second.
- The store has a second copy of the text, to know what an edit replaced: about a byte for each character.
- A tab in a group that was not shown yet has no view of it: it is made when it shows.

## Found by the tests

- A tab with edits that was split was not marked in its new group, so closing the old group would have thrown the edits
  away without a question. Fixed in `EditorGroups.open`.

## Left

- Parts 31 and 35: `TabsStore.keepsFirstGroup` keeps the first group while the Diff tab or the Log shows in it.
- Part 52: the two switches. Part 66: what sleeping saves in the app.

## Speed and memory

Not measured with this part yet. The library test "a key in a long text, in one editor and in two" prints both into the
log of job L, for 4000 and 14000 lines. The app's memory with 20 tabs before and after they sleep is not measured by
anything: part 66.

## By hand

- Cmd+\\ in a file, type in both groups in turn, press Cmd+Z in each, close one.
- Drag the line between two groups, then double click it.
- Click into the text, the strip and an empty place of a group, and look which strip is dimmed.
- Type Japanese or an accent with a dead key in one of two groups, then Cmd+Z.
- Drag a selected word to another place, in one group and into the other one; Cmd+Z.
- Leave tabs hidden for 15 minutes (or 5, in `settings.json`), then click them.

## What its macOS run showed

Run 51996202932 (`d7da60af`), read in part 19. The library: 3 of 788 tests failed, all about places in long texts. The
window tests: 3 of 71 failed, two for the same reason. The third, and all pictures, showed that **the editor area was
blank**: `onGeometryChange` around the split grid hid from the shell that the grid grows, so it had no height. Part 19
fixed both.

## Not checked on macOS yet

- That `ui/swift` and `native/App` compile with this part. They were read once more as the compiler would, no more.
- The library's tests and its match with ui/web, the window tests, the native pictures of the scenes, and the two apps'
  pictures side by side.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51993157858 | first push | F, W | passed |
| 51993157881 | first push | K | 4 of 627 tests failed: the unmarked tab above, a question that took shared edits for new ones, and a test without its file |
| 51993679811 | `70625c93` | F, W | passed |
| 51993679879 | `70625c93` | K, S | passed, 627 tests; three of the six new pictures looked at |

The run of the last push is on the pull request: it cannot be named in its own commit. After `70625c93` only the window
tests and this file changed.
