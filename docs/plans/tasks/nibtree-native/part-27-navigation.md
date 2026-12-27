# Part 27: Navigation Bar, Back and Forward

## Goal

The path of the open file with its popups, in all its places, and moving back and forward through places visited.

Features finished here: `navigation-bar`, `navigation`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-26.md`.
- `library-gaps.md`: G17.
- What it must do, in `docs/wiki/`: `usage/Navigation-Bar.md`, `developer/How-the-Navigation-Bar-Works.md`,
  `usage/Navigation.md`, `developer/How-Navigation-Works.md`.
- `src/lib/navBar/`.
- `src/lib/stores/navHistory.ts`, `navigation.svelte.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NBreadcrumbs`, `NCrumbPopup`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-27, while part 25 was tested. **Order**: the history (1), going back and forward (2), the bar's rules
(3), the bar (4), tools and scene (5). After 2 is a clean stop: if the session is over half full there, end with
everything pushed, `editNavigationBar` still in `WaitingCommands`, and name what is left.

**1. The history**, pure and in the kit: `navHistory.ts` with its tests. A place is a file, a commit in the Log or a
file in Changes, all three from the start: parts 28 and 33 only record theirs.

- Lines count from 0 here, `TextPlace` from 1. Compare files by `PathKey`: two spellings are two files.
- Less than 10 lines away is the same place, and refines it. More is a new one, and forgets what was ahead. 50 places
  back at most; `forward` has no limit of its own.
- A commit without a file keeps the file that is recorded for the same commit (`refine`).
- `travel` moves first and shows then, so that what the opening file records refines the new place. A place that is
  gone goes with every other place in that file, and the next one is tried. After a step that was cancelled everything
  is as before.

**2. Going back and forward.** One store for each window, `NavigationStore`.

- Record where the caret settles: `OpenEditor.moved` tells of every pane. Not a move that came from the other group's
  typing (`followsEnd` and the like), nor one that reading a file again made. A text without a file, a commit's tab
  and a terminal are no places.
- Record also when a file's editor opens, after its caret is where it belongs: a tab that comes back at the start has
  its old line, and "line 1" recorded before it would be a place nobody was at.
- Every opening goes through `FilesInEditor.show(_:at:)` (part 25). Do not record in it as well: the caret does it.
- One step at a time: a second key while a file loads does nothing. With nothing left, and a place skipped because it
  is gone: "Nothing left to go back to" or "Nothing left to go forward to", with "Those places no longer exist.".
- Is a file there: a tab of it is open, or `TabsStore.isGone` says no. A file outside of every folder counts as gone.
  A tab whose file went away on disk forgets its places (`FileStore`, where it finds that out).
- Going back never closes, saves or reads again anything. A tab with unsaved edits just shows. A line past the end of
  a file that got shorter is its last line.
- Other folders in the window empty the history. The caret's group: `targetGroupFor` in the web, the group where the
  file shows already, else the focused one.
- The two buttons in `MainHeader` are off for good now: they follow `canGoBack` and `canGoForward`, and so do the
  menu's items. The side buttons of a mouse (3 and 4) do the same: a local monitor for `.otherMouseUp` of this window,
  which takes only these two.
- The keys are Ctrl+- and Ctrl+Shift+-, and they work from the editor, the find bar and the panels, not over a dialog
  or a popup.

**3. The bar's rules**, pure: `navBarModel.ts`, `navBarView.ts` and what `navListing.svelte.ts` does, with their
tests. `FileCrumb` has the crumbs of a file already: make it the one type for both.

- The popup of a file's crumb lists its folder. The workspace crumb is there only with several folders.
- A listing that comes late, after another crumb was opened, is dropped. It says "Loading...", "Empty folder", the
  core's error, or "Only the first 5000 entries are shown".
- `list_directories` gets the roots of the repositories; the Files panel asks it already, so use its call. The bar
  does not take the panel's rows: a folder may be closed or hidden there.
- Without a match there is one row, `Search everywhere for "..."`, which opens Search Everywhere on Files with that
  text.

**4. The bar**, in three places: the file's toolbar, the screen without tabs (`EmptyMain.svelte`), and floating over
the focused group when neither shows it. `NBreadcrumbs` and `NCrumbPopup` are there; G17 is what is between them:
where a crumb is, so that the popup hangs under it, also after the bar scrolled or went narrower.

- Cmd+Up opens it on the folder of the file. In the editor Cmd+Up opens the bar too, while in a field, the find bar's
  as well, it moves the caret (`textFieldKeeps`).
- Right goes into a folder and never opens a file. Left goes up. Return does both, with Cmd to the side. Escape
  empties the filter first and closes then. A press on the crumb that is open closes it; one elsewhere closes the bar
  and does what it does.
- The keyboard goes back to where it was after Escape, and into the file after a pick. Part 25 found how:
  `NCommandPaletteControl.dismiss`, `WindowPopups` with `isDrawn`, and keys typed before the field is ready. Letters
  must never reach the file under the bar.
- Double Shift, Cmd+P and Cmd+E do nothing while it is open: add it to what `isDialogOpen` asks.
- Left and Right with a text in the filter move through the folders too, as in the current app, and not the caret.
  While an input method composes they are its own.

**5. Tools and scene.** `get_state` and `close_dialog` know the bar as the current app's do (`handlers.ts`, look for
`navBar`). Scene `navigation-bar-messy`: a path of 10 levels in 960 by 600 with a popup open, light and dark; another
step in it opens the bar by its command.

Try in the app, besides the list of the part: Back after a click 200 lines away, after Cmd+P with a line, across two
groups, across a closed tab, to a deleted file; Back and at once typing; a folder of 5,000 files; a folder that cannot
be read; names in Arabic and with an emoji; Cmd+Up in the find bar, which stays there.

From part 26: `WindowPopups.openSearch` takes a tab but no text; it needs one for the row "Search everywhere". The debug
tool `test_window` picks the window that the tools act on, for places in two windows. `NInput.control(_:)` and
`NCommandPaletteControl.focusField()` give a field the keyboard. Replace in Files changes files on the disk: a place in
one of them stays, on its line or on the last one.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the history and the bar's model.
3. Close G17 and build the bar with its popups.
4. Add the scene `navigation-bar-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `NavHistoryTests`, `NavBarModelTests`, `NavBarViewTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A path of more than 10 levels in
  a narrow window; A place in a file that got shorter; Back across a closed tab.
- Every job named under Known facts passes on the PR's last commit.
- G17: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Click through folders in the popup, then go back.
- Do not tick README Status: the advisor does after the merge.
