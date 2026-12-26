# Part 16 results: editor tabs

## Check list

"Kit" is a test of `native/Kit` (job K, Linux), on a core that the test plays. "Window" is a test with a real window in
`native/App` (job A), "library" one of `ui/swift` (job L) and "scene" a picture of both apps (jobs A, S and P). **Every
line that says window, library or scene waits for macOS.**

Opening:

- [x] A click opens the preview tab and the next click replaces it, a double click opens one that stays: kit.
- [x] A new tab goes after the one that shows, never among the pinned: kit.
- [x] Double click on a tab, Keep Open and edits keep a preview: kit.
- [x] The Files panel follows the tab that shows, renamed files and the Trash: kit.
- [ ] The clicks themselves: by hand.

Closing:

- [x] Close, Close Others, Close to the Right, Close All, and which tab shows then: kit.
- [x] Pinned tabs stay with the last three and with the tab limit: kit.
- [x] Closing with unsaved changes asks, with the current app's words; the same close asked for twice asks once; what
  opened or was edited meanwhile stays: kit. Nobody can make such a tab before part 17: a test sets it.
- [x] Reopen Closed Tab: at the old place, pinned again, the last one first; files that are gone are passed over: kit.
- [ ] Cmd+W closes the tab, and does nothing without one and in the welcome screen: window.
- [ ] A middle click: by hand.

Order and looks:

- [x] A drop lands where the strip showed it, on its side of the pinned tabs: kit.
- [x] Next Tab and Previous Tab go round: kit.
- [ ] One row, rows, and the one tab's name in the middle: scenes `tabs-many`, `tabs-wrapped`, `tabs-single`, and window.
- [ ] Tab, Shift+Tab, Return and Space on the names and close buttons (G13): the order is tested in the library; by hand.
- [ ] Dragging in one row and across rows, the wheel, Escape: by hand.

After a restart:

- [x] Tabs come back with their flags, their order and the one that showed: kit.
- [x] Leaving a workspace, closing the window and quitting save at once: kit for the first, the others read in the code.
- [x] Files that are gone or outside the workspace are left out without a word: kit.
- [x] A core that does not answer opens nothing, and the saved tabs stay: kit.
- [x] A tab opened meanwhile, or another workspace, keeps an old answer away: kit.
- [x] A session of a split editor shows as one group, and stays whole in the file until something changes: kit.
- [x] Two windows: each changes only the tabs of the workspace it has open, and the order of the others stays: kit, for
  the data; two real windows were not tried.

Edge cases:

- [x] 40 tabs with long names: kit. How they look: scene `tabs-many` has 15, not checked on macOS.
- [x] Two files with the same name in two repositories get their folders: kit; scenes.
- [x] A tab whose file was renamed or deleted outside stays, and its view says that the file is gone: kit for the tab;
  the view is not checked on macOS.
- [x] Names in every script, emoji, spaces, brackets, a name longer than a tab, an empty file: scenes and window.
- [x] Two spellings of "é" are two tabs in the rules: kit. The strip takes them for one (G35).
- [x] More than 64 tabs come back: kit.
- [ ] A small window, light and dark: window, not checked on macOS.

Compared with the current app's source: the labels "Keep Open", "Close to the Right" and "Copy Relative Path", and the
keys Cmd+W, Shift+Cmd+T and Shift+Cmd+], are the same.
