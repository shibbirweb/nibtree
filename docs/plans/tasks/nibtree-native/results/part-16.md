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
- [ ] One row, rows, and the one tab's name in the middle: scenes `tabs-many`, `tabs-wrapped`, `tabs-single`, and
  window.
- [ ] Tab, Shift+Tab, Return and Space on the names and close buttons (G13): the order is tested in the library; by
  hand.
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

## Done

- Kit rules: `TabKind` and `TabTitle` (every kind of tab the current app has, read from its path, with name and
  tooltip),
  `EditorTab` and `TabStripState`, `EditorGroups`, `TabLabel` and `TabHints`, `TabLimit`, `ClosedTabs`, `GroupLayout`,
  `TabSession` and `OpenTabs`, `TabMenu`, `StartAction`.
- Kit stores: `TabsStore` in three files. `WorkspaceStore.tabs` tells it of a workspace that opens, goes or loses a
  folder. `FilesHost.Tabs` is filled by `TabsStore.serve`, and `FilesStore.openedFile` is the tab's file, in one place.
- `openTabs` left `WindowState.later`; both apps check it with `state-cases.json`.
- App: `EditorArea` (the strip, a plain view of the file, and the ways to start of `EmptyMain.svelte`), `EditorTabs`,
  the
  five commands. The stand-in of Cmd+W is gone.
- Library: the keyboard in `NTabStrip` (G13 closed).
- Scenes `tabs-many`, `tabs-wrapped`, `tabs-single`, and the step `openFiles`.

## Differences from the current app

- When the core cannot say which files exist, both open nothing. The current app then forgets the saved tabs as soon as
  the workspace is left; here they stay.
- What was restored is written only once something changed. So a file that is gone for a while, on another branch for
  example, comes back later; the current app drops it from the file when the workspace is left.
- `files_exist` looks at 64 paths in one call; here it is asked as often as needed.
- A renamed file does not count as a closed tab. There its old path goes to Reopen Closed Tab, which then finds nothing.
- With Reopen tabs on start off nothing is written. There, with Remember unsaved changes on (as it is at first), the
  workspace's saved tabs are replaced by the unsaved ones. Part 17 brings those and should look at this again.
- A folder taken out closes only the tabs that lie in no other folder of the workspace.
- While a question about unsaved changes is open, a tab that gets edits meanwhile stays open.
- A change selected in the Changes panel does not take the screen from a tab, as there is no Diff tab before part 31.
  With Auto the status bar is then about the tab's repository.

## Left

- Part 17: the text in place of `TabContent`'s plain view, `setDirty`, `positions` in `TabsStore` (kept as they were
  saved), texts without a file, and the questions of `WindowController.mayClose` and of closing a workspace.
- Part 18: more groups. `EditorGroups` has ids and a focused one, `TabSession` reads and writes the layout, and
  `TabsStore.restore` shows it merged. `EditorGroups.apply(limit:)` counts each group on its own until then.
- Part 31: `EditorTabs.diffTab` is the place of the Diff tab, and `MenuInputs.read(_:)` says `.file` or `.none` only.
- Part 49: a terminal's name, menu and folder; `TabsStore.onClosed` tells which tabs closed.
- Off until their parts: in the menu Split Right, Split Down and Move to Right Group (18), Show Local History, Compare
  with Clipboard and Compare with... (57); in the empty editor Show the Log (35), Go to File and Search Everywhere (25)
  and Navigation Bar (27).
- The + after the tabs has no keyboard focus (G13).

## Decisions

- A tab limit, a restore and a reopen go through the same `apply`; only following a renamed file does not, as nothing
  closed.
- The shown tab is held apart from the groups, so the Files panel and the status bar are not drawn again when another
  tab
  closes.
- The core sorts the keys of a file, so the order of the workspaces in `openTabs` is lost at a restart in both apps.
  `OpenTabs` keeps it while the app runs, also when another window writes the file.
- Paths in the step `openFiles` are not clicked in the Files panel, whose rows must be near the ones in view: both apps
  open them through their store.

## By hand

- Drag tabs in one row, near its ends, and across wrapped rows; drag one before a pinned tab; press Escape on the way.
- With Keyboard navigation on in the system's settings: Tab into the strip, through it and out at both ends, Shift+Tab
  back, Return and Space on a name, a close button and a pin.
- Cmd+W until no tab is left, then once more; Shift+Cmd+T; Shift+Cmd+] and Shift+Cmd+[.
- Middle-click a tab, turn the wheel over many tabs, double-click a preview.
- Right-click a tab and use each item that is on.
- Quit with tabs open and start again; delete a file in Finder while its tab shows.
- Two windows with two folders: open tabs in both, quit, start again.

## Part 15's last macOS run

Run 51959091601 (`396dac62`): Native app, the Swift library and Rust on macOS passed, so the file in the Trash that kept
its row is fixed on the real core too. The job with both apps' pictures from one Mac (P) was still waiting for a runner.
Instead the native pictures of job A were looked at beside the current app's from Linux: `files-menu`,
`files-menu-folder` and `files-menu-many` in light, `files-rename` and `files-cut` in dark. The items, the rows that are
off or faded, the keys, the message under the name and the places are the same. What differs is in the scenes' `missing`
or comes from Linux's fonts. Nothing had to be fixed.

## Not checked on macOS yet

The app and the library compiled nowhere yet for this part, as only a Mac can do it. The queued run has to prove:

- `native/App` and `ui/swift` compile without a warning, and their tests pass, `EditorTabsTests` and "Tab strip keyboard"
  among them (jobs A and L).
- `NTabStrip` and `NEditorTab` still match their web twins (job L).
- The native pictures of `tabs-many`, `tabs-wrapped` and `tabs-single`, light and dark, and the empty editor in all other
  scenes (jobs A and P). The current app's side was looked at: it shows the pinned tab, the two `.gitignore` with their
  folders, the preview in italics and the lone name in the middle.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51962317011 | first push | F, W | passed, with the tabs' cases of `state-cases.json` |
| 51962317022 | first push | S | passed; the pictures of the three new scenes looked at |
| 51962317022 | first push | K | compiled; 2 of 512 tests failed, both wrong tests: the list of commands that work, and a preview tab that another tab replaces |
