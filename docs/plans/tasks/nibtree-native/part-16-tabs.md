# Part 16: Editor tabs

## Goal

The tab strip over a plain file view: preview and pinned tabs, reorder, wrap, single tab title, limits, close and
reopen, the tab menu, and tabs that come back after a restart.

Features finished here: `tab-strip`, `single-tab-title`.

Features begun or continued, not finished: `editor` (until part 17).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-15.md`.
- `library-gaps.md`: G13.
- What it must do, in `docs/wiki/`: `usage/Pin-Reorder-and-Wrap-Tabs.md`, `developer/How-Tabs-Are-Arranged.md`,
  `usage/Single-Tab-Title.md`, `developer/How-the-Single-Tab-Title-Works.md`, `usage/Editor-and-Tabs.md`,
  `developer/How-the-Editor-Works.md`.
- `src/lib/stores/tabs.ts`, `tabSession.ts`, `closedTabs.ts`, `tabLimit.ts`, `tabHints.ts`, `pseudoTabs.ts`.
- `src/lib/views/EditorTabs.svelte`, `editorTabInfo.ts`, `editorTabMenu.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Tabs of all kinds (files, commits, branches, terminals) live in one list by path; the kinds of later parts must fit
  without a change here.
- Components it is made of: `NTabStrip`, `NEditorTab`, `NMenu`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-26 while part 15 ended. Names are fixed; what is inside may change when the compiler says so.

- Kit, `Rules/`, each with the cases of its web test: `EditorTab` and `TabStripState` (`tabs.ts`), `TabHints`,
  `TabLimit` (`tabsToEvict`; the setting is read already by `SettingValues.tabLimit`), `ClosedTabs`, `TabSession`.
  Compare paths with `PathKey`, never as `String`: two spellings of "é" are two files.
- Kinds of tabs: one `TabKind` read from a path (`pseudoTabs.ts` and the files it imports), with a case for each kind,
  so that parts 17, 18, 31, 36, 37, 45, 49 and 57 only fill in a name, an icon and a tooltip. Now only files open. The
  prefixes must be the current app's.
- One group now, several in part 18: the store holds a list of groups with ids and the focused one, as
  `editorGroups.ts`, and its functions take a group id from the start. Port only what one group needs: opening, closing,
  `mapGroups`, `closedBetween`. No layout, no split.
- Kit, `Stores/TabsStore` (`repo.svelte.ts` 1156 to 1970, the parts about tabs), in several files:
  - Every change goes through one door as `applyGroups`: pinned tabs first, closed ones onto the stack, told to
    listeners, the shown tab counts as used, the session saved after `TABS_SAVE_DELAY_MS`.
  - `openFile(path, pin)`: only a new file tab meets the limit, a click on a tab does not. `setDirty` is ready for part
    17, and a test turns it on: closing then asks "Unsaved Changes" with the current app's words, and the tab limit
    passes over it.
  - While that question is open the tabs may change: close what is there after the answer, not what was before it. The
    same close asked for twice asks once.
  - Restore: `files_exist` (part 15 left it), then again a check that it is the same workspace and that no tab was
    opened meanwhile. A file that is gone or outside the workspace is skipped without a word. If the core fails nothing
    is restored, and then the saved session must not be overwritten by an empty one: say what the current app does.
  - The caret's place in a session is read and written back as it was until part 17 sets it.
  - Leaving a workspace saves its session at once; so do closing the window and quitting. Look at how
    `SettingsStore` waits for its last write.
- `openTabs` in `state.json` is one of `WindowState.later`: take it out of there with its own type, checked as
  `parseTabSessions` does (50 tabs, 30 workspaces, the most recent last). JSON objects have an order in the web's file
  and none in a Swift dictionary: keep it, or the wrong workspace is dropped. A session with several groups is kept
  whole when nothing changed; when it is shown in one group, merge as `mergeGroups` does.
  - Two windows write the same file. Only the workspace that a window has open may be changed by it.
- Fill `FilesHost.Tabs` from part 15 (`unsaved`, `follow`, `close`), and make `MainWindow.openFile` the store's. The
  Files panel's `openedFile` is then the active file tab, in one place, not two.
- A file renamed or deleted outside the app: the current app keeps its tab. Do the same, and show in the plain view
  that it is not there.
- Plain file view: the name and path in the editor area, or its text without editing if `read_worktree_file` makes that
  a few lines. No editor: part 17 replaces it. The empty screen (`EditorArea`) comes back when the last tab closes.
- App, `EditorTabs`: `NTabStrip` with `scroll`, `wrap` and `single` (`showsTabAsTitle`), look by `roundedPanels`, icons
  and tooltips from `editorTabInfo.ts`. File icons: look at what the current app draws in a tab with the setting on; it
  gives "file" for every file here.
  - `onReorder` gives places, `moveTab` wants gaps: one more when it lands past its own place (`EditorTabs.svelte`).
  - The Diff tab comes with part 31; leave its place in front, and count it in `showsTabAsTitle`.
- The tab menu as in `editorTabMenu.ts`, its lines made in the kit as `FilesMenu` is, items of later parts off: Split
  Right, Split Down and the move to a group (18), Show Local History and the Compare items (57).
- Commands: take `fileCloseTab`, `fileReopenClosedTab`, `windowNextTab`, `windowPreviousTab` and `windowPinTab` out of
  `CommandId.waiting` and give them to `CommandRunner`; fill `tabCount`, `closedTabCount` and `isTabPinned` in
  `MenuInputs`. Cmd+W is a stand-in for Close Window now (`CommandRunner.standIns`): it closes the shown tab, and with
  none it does nothing in a window with a folder (`closeTab` in `menuActions.ts`); look at the welcome screen's case.
- G13: in the web a tab is two plain buttons (`EditorTab.svelte`): Tab reaches the name and then the close button,
  Return and Space press them, and there are no arrows and no Delete. Give the same, with the focus ring, and no more.
  The strip must stay as fast: its events are handled by the strip, not by each tab.
- Scenes, both apps, light and dark: `tabs-many`, `tabs-wrapped`, `tabs-single`, on the messy demo with two files of
  the same name in two repositories, a preview tab and a pinned one. A step `openFiles` for both apps; the web's
  double click pins.
- Speed: 40 tabs with long names, one closed and one opened: only the strip and the view are drawn again, not the
  panels. Labels are made once for a change of the tabs, not for every tab.
- Tests never touch the owner's or the runner's real files, and post no clicks or keys to the system.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the tab rules and the session.
3. Close G13 and build the strip with its three looks.
4. Add the scenes `tabs-many`, `tabs-wrapped` and `tabs-single`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `TabsTests`, `TabSessionTests`, `ClosedTabsTests`, `TabLimitTests`, `TabHintsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: 40 tabs with long names; Two
  files with the same name in two repositories; Closing with unsaved changes; A tab whose file was renamed or deleted
  outside.
- Every job named under Known facts passes on the PR's last commit.
- G13: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Drag tabs in one row and across wrapped rows.
- Do not tick README Status: the advisor does after the merge.
