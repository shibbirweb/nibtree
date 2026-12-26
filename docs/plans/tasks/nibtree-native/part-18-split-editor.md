# Part 18: Split editor and sleeping tabs

## Goal

Editor groups beside and under each other, tabs moved between them, one text shared by two editors of a file, and
hidden tabs that let their views go.

Features finished here: `split-editor`, `unload-hidden-tabs`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-17.md`.
- `library-gaps.md`: G14.
- What it must do, in `docs/wiki/`: `usage/Split-Editor.md`, `developer/How-the-Split-Editor-Works.md`,
  `usage/Unload-Hidden-Tabs.md`, `developer/How-Unloading-Hidden-Tabs-Works.md`.
- `src/lib/stores/editorGroups.ts`, `groupLayout.ts`, `tabSleep.ts`.
- `src/lib/views/EditorGroupContent.svelte`.
- `src/lib/editor/sharedDocs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NSplitGrid`, `NTabStrip`, `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-26 while part 17 was reviewed. Names are fixed; what is inside may change when the compiler says so. The
first rule of part 17 stays: **no edit is ever lost.** A file in two groups is one text, saved once.

- Kit, `Rules/EditorGroups` (there with one group since part 16) gets what `editorGroups.ts` exports: `openTarget` with
  `toSide`, `dropEmptyGroups`, `canSplit`, `splitGroup`, `moveToOtherGroup`, `closeGroup`, `setGroupRatio`,
  `mergeGroups`, `groupEvictions`, `sideOf`, `restoredGroups`. It holds a `GroupLayout`. Bring the cases of
  `editorGroups.test.ts` over, not only their names.
  - The tab limit counts the tabs of all groups together; `apply(limit:)` still goes group by group.
  - A commit, terminal or Git tab is in one group only: splitting it moves it. A file or Untitled text may be in two.
  - The first group stays while the Diff tab or the Log shows in it.
- Kit, `Rules/GroupLayout` (read and written since part 16) gets `splitting`, `settingRatio` by path, `rects`,
  `splitters` and `direction`. Ratios stay in 0.1 to 0.9, at most 8 groups. A session with more tabs than one group
  has, which part 16 folded into one, comes back as its groups now: look at `restore(in:)` in `TabsStore+Session`, and
  at a saved layout that is broken.
- One text, two editors. Today an `NCodeDocument` owns one text view, and `NCodeDocumentHost.hold` takes it away from
  the place that showed it. Split the two: the document keeps what belongs to the file (the storage, the line starts,
  the colors, Undo, indentation), and each group has a view of it with its own caret, selection, scroll place and
  wrapping. Several layout managers on one `NSTextStorage` are made for that, so nothing has to be sent from one view to
  the other as `sharedDocs.ts` does.
  - `FileStore` and `UntitledStore` stay one for each file. What asks for a caret gets it from the view of the group
    that has, or had, the keyboard: `position`, `caretLines` (an auto save leaves the lines of **both** carets alone),
    the status bar.
  - Undo: the current app has one history for each view. One for the file is the safe way with one storage: say it in
    the results as a difference. Undo in one group must never move the caret or the view of the other one.
  - A change from the disk, a clean-up at save and an edit in the other group keep the line at the top of every view.
  - The view of a group goes when its tab leaves that group; the document goes with the last one. Moving a tab to
    another group keeps the text, the unsaved mark, Undo, the caret and the scroll place.
  - `TabSession` saves a place for each file. See what the current app does with two groups on the same file, and do
    the same.
- Closing with a question: only edits that no other group shows are asked about (`closeGroup`, Close Others, Close All
  in one group). `FilesInEditor.closed` hears of a tab only when it is in no group any more: `EditorGroups.closed(in:)`
  says so already; test it with a file in two groups, edited.
- Kit, `Rules/TabSleep` (`tabSleep.ts`), and `TabsStore` or `FilesInEditor` checks every 30 seconds. What sleeps is the
  text view with its document; the tab stays. Never one with unsaved edits, one being read or saved, one whose text
  could not be kept, or one that a group shows, also when the Log covers it. Look again right before it goes: an edit or
  a save may have begun since the check. The place is noted before it goes, and the file is read again when it shows.
  Settings `unloadHiddenTabs` and `unloadHiddenTabsMinutes`. A tab in two groups sleeps when both are hidden.
  - Prove that the memory goes: a test holds the text view weakly and sees it gone after sleep, and after a tab closed.
- Commands of the Window menu: the eight of `GROUP_COMMANDS` leave `CommandId.waiting`, with the reasons of
  `groupReason` in `registry.ts`; `MenuInputs.editorGroups` gets the count and the focus. Cmd+2 with one group splits
  it. With Settings > Editor > Split editor off all groups become one, and no text is asked about for that. The tab menu
  (`Rules/TabMenu`) gets its split and move items, with the name of the side when there are two groups.
- Open to the Side in the Files panel, which part 15 left grey, works now, also for several files.
- App, `EditorArea`: `NSplitGrid` with `NResizeHandle` on each splitter; a double click makes both sides even. A group
  is `EditorTabs` and its content. Strips of the groups without the keyboard are dimmed. Rounded and flat panels.
- G14: the text view tells when it gets the keyboard, by a click, Tab, a command or Find later: use that for the focus
  of the group, not a watcher of the whole window. Focus Next Group and the like give the keyboard to the text of that
  group, or to its strip when it has no text.
- Never check state of the whole program after a wait in a window test (fonts, file icons): give the window a
  `TakenLooks`.
- Real windows in tests: the same file in both groups, typed in turn, saved once, undone; a split of a split; close the
  last tab of a group; a drag of the line; 8 groups in the smallest window; a tab that sleeps and comes back at its
  place; one with edits that never sleeps.
- Scenes, both apps: `split-right`, `split-grid` (three groups, the same file twice), `split-small` in the smallest
  window. Light and dark.
- Speed and memory, on the runner: a key in a file of 4000 lines that two groups show, next to one group; the app's
  memory with 20 tabs before and after they sleep. Say what was measured and what was not.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the groups, their layout and which tab to let go.
3. Share one text store between two text views: an edit, undo and the unsaved mark show in both.
4. Close G14: the active group follows the keyboard.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `EditorGroupsTests`, `GroupLayoutTests`, `TabSleepTests`, `SharedDocsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The same file in both groups,
  edited in turn; Closing the last tab of a group; A sleeping tab with unsaved text, a place and folds.
- Every job named under Known facts passes on the PR's last commit.
- G14: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Split, type in both, close one.
- Do not tick README Status: the advisor does after the merge.
