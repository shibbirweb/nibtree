# Milestones: what the owner can try

At each milestone the advisor sends the owner the run id and the list below. The app is the artifact
`nibtree-native-app`; how to download and open it is at the end of `ci.md` (part 1 confirms the exact lines). A copy
opened this way keeps its settings in `~/.nibtree-native`, so nothing in the current app changes. Try git actions on a
demo or a copy, not on work that matters: `native/scripts/make-messy-demo.sh <empty folder>` (from part 3) makes one.

What the owner finds wrong becomes the next part's first step, or a part of its own (`Nb`).

## M1, after part 4: a window that opens a real repository (run: 51693264881)

The app of that run started and listed the messy demo as git does; its job failed only on two tests about deleted
folders (part 5). Download: `gh run download 51693264881 -n nibtree-native-app`.

- Open the app, then a real project with File > Open Folder. Repositories, branch and changed files are right.
- Open the messy demo: the repository inside another one is there, long names end in "..." and nothing overlaps.
- Change a file in another editor: the list follows. Commit in a terminal: the file goes away.
- Move the window by its header, double click the header, go full screen, make the window small.
- Light and dark: does it look like the current app beside it?

## M2, after part 13: the shell (run: 51878672870)

All jobs passed on commit `1524932f`. Download: `gh run download 51878672870 -n nibtree-native-app`. On the welcome
screen Clone, Settings, All settings and What's New do nothing yet (parts 44, 52, 63).

- The welcome screen: recent folders, search, a folder dropped on it.
- Two windows with two projects; quit and start again: both come back in their places.
- Every menu, and the shortcuts you use most. Grey items wait for their part.
- Move the activity bars, drag every panel edge, switch rounded panels, try three color themes in the settings file.
- Switch repositories with the keyboard.

The owner said yes on 2026-12-26 to merging this into `develop`. Parts 14 and 15, the Files panel and its file operations,
go along; what to try in them is in their results files, under "By hand".

## M3, after part 24: files and the editor (run: )

- Browse a large project in the Files panel; rename, copy, move and trash files; drag with Finder.
- Edit real files for half an hour: typing, undo, several carets, folding, completion, find and replace.
- A 4000-line file: scroll it fast with the minimap and sticky scroll on.
- Quit with unsaved text and start again. Change an open file in another editor.
- Split the editor with the same file on both sides. Type with an accent, and in Bangla.

What parts 14 to 24 checked themselves, each line above (2026-12-27; no macOS run has part 24 yet, so its app was the
one built on the laptop):

- Files panel: tested in the kit and seen in pictures. Clicks, drags and Finder were never tried by hand.
- Typing, undo, several carets, folding, completion, find and replace: tried in the running app through its tools, with
  random edits that gave the exact text back. Nobody worked in it for half an hour.
- The 4000-line file: opened, searched, replaced and paged through. Never scrolled with a wheel.
- Unsaved text and a new start: tested in windows (part 17). A change on disk: also tried in the app, with the find bar
  open (part 24).
- The split: tried, with folds and Replace All. An accent as pasted text only; no input method, and Bangla only in the
  tests of the search.

## M4, after part 34: a day of git (run: )

- Go to File over all repositories, Find in Files, symbols, Recent Files.
- Stage files, hunks and single lines; commit, amend, undo; in two repositories.
- Push and pull over SSH and HTTPS, with a password asked for once.
- Read the same diffs in both apps, in all four looks. Peek at a change and revert it. Blame.
- Could you do a normal work day with it? What made you go back to the current app?

## M5, after part 48: all of git (run: )

- The log of your largest repository: scroll, filter, open a merge commit.
- Create, rename, compare and delete branches; every dialog of the Git menu in a test repository.
- A merge with conflicts from start to commit, in the merge tool and in the editor; one that you abort.
- `git mergetool` from a terminal. Interactive rebase, stash, shelf, a worktree, a submodule.

## M6, after part 57: terminal, settings, Markdown, media (run: )

- Work in the terminal: vim, less, htop, a long build, split panes, a click on a path in an error.
- Go through every section of Settings, search in it, change a shortcut.
- Write a Markdown page in both views, with a diagram. Open a picture, a PDF and a changed picture.
- Local History: bring back a deleted file.

## M7, after part 64: everything (run: )

- Run an AI agent, answer its question, start a task. The usage readout and Keep Awake.
- Sign in to GitHub, share a test project, make a gist.
- Connect an agent to the MCP server; let it open a file.
- Read `features.md`: is anything missing that you use?

## M8, after part 69: ready to install (run: )

- Install from the disk image. Read `measurements.md`: memory and speed beside the current app.
- Use only the native app for some days. Decide about the first beta (README, Open questions).
