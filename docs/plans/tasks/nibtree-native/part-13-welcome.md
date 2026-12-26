# Part 13: Welcome screen

## Goal

The start page with recent folders and workspaces, search, Open, Clone (its dialog comes in part 44) and the quick
settings.

Features finished here: `welcome-screen`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-12.md`.
- What it must do, in `docs/wiki/`: `usage/Welcome-Screen.md`, `developer/How-the-Welcome-Screen-Works.md`.
- `src/lib/views/Welcome.svelte`, `src/lib/views/welcome/`.
- `src/lib/views/welcomeModel.ts`, `recentEntries.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NTile`, `NSearchField`, `NListRegion`, `NThemeSwatch`, `NLogo`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 2).

## Code

Read 2026-12-26 at part 12's end. Names are fixed; what is inside may change when the compiler says so.

- **First:** nothing of part 12's `native/App` code was compiled on macOS when it merged. Read jobs A, L and P of its
  PR 285 (it also proves part 11's app side), fix what they show in a commit of its own, tick the open lines of
  `results/part-12.md`, and look at its six new scenes in both apps.
- **This part ends milestone 2, so it differs from D18: it is merged only after jobs A and P passed on its last
  commit.** Make the PR ready early and push rarely, as each push takes the macOS jobs out of the queue. Restart jobs
  that were dropped without a runner. Write the run id of the artifact into `milestones.md`.
- Kit, `Rules/WelcomeList`: `welcomeModel.ts` with every case of its test: `projectInitials`, `entryPaths`,
  `entrySubtitle`, `filterEntries`, `moveSelection`. `RecentEntry.all(state, besides: nil)` is the list and
  `ProjectColor.of` the color; the entry's key must be the same string as `OpenWorkspace.id`, or the tile and the
  header's glow differ. A test compares the two for a folder, several folders and a workspace file.
- Kit, `WindowState+Recent`: remove one entry of each kind (`removeRecent`, `removeRecentWorkspace`,
  `removeRecentWorkspaceFile` in `settings.svelte.ts`). The recent lists are shared by all windows: another window's
  welcome screen follows.
- App, `WelcomeScreen` with `WelcomeProjects`, `WelcomeCustomize`, `WelcomeLearn`, one file each. `MainScreen` shows it
  in place of the shell while no folder is open, under the same overlays: questions, toasts, menus, Shortcuts, the card
  while a folder opens. `EditorArea`'s "Open a folder to start" goes. The bars and the status bar are not there.
  - Not saved: it opens on Projects each time. The strip over it moves the window; the window's own buttons sit there.
  - The version is `AppInfo.version`.
- Projects: the search field keeps the keyboard. Up, Down, Home and End (these two only while it is empty), Return, Cmd+
  Return for a new window, Escape clears, Delete or Cmd+Backspace on an empty search removes. The pointer picks too, but
  a list that scrolls under a resting pointer must not move the choice. A row that is picked by a key scrolls into view.
  - G33: an `NList` does not hear an `NInput`'s keys. `NSearchField` types through `NInputBoxField`: give it a way to
    offer its keys to the owner first, as `NInput.onKey` does inside the library, and say so in `library-gaps.md`.
  - G34: here the field has `autofocus` in the current app too, so macOS giving it the keyboard is right. Check that a
    window that opens a folder at the start does not flash the welcome screen first, nor takes the keyboard for it.
  - Click opens, Cmd+click in a new window, right click and "..." the menu: Open, Open in New Window, Reveal in Finder
    (one path only), Copy Path or Copy Paths, Remove from Recent Projects. Toasts go through `WindowMessages`.
  - A folder that is gone: what the current app does (its toast), and the entry stays.
  - `stateLoadError` shows its notice, also with an empty list. Use what `SettingsStore` knows of a broken `state.json`.
  - 100 entries: `lazy()` rows, if the pictures stay the same.
- **A folder dropped on it** (step 3): the current app has no such thing, but the plan and milestone 2 want it. One
  folder opens, several open as one workspace, a workspace file opens as such, another file says in a toast that it
  is not a folder. Write it down as an addition.
- Customize: theme, the picker of color themes for the mode in use (`ColorThemePicker.svelte`: groups, swatches, "In
  use"), both font sizes with their ranges, rounded panels. Each applies at once and is saved, a slider once at the end
  of its drag. Build the picker for part 52 to use again.
- Learn: documentation, Keyboard Shortcuts, What's New.
- Clone (part 44), Settings and All settings (52), What's New (63) have nothing to open yet: they look as in the current
  app, and are off if that does not change the picture; else a click does nothing. Name them in `missing`.
- Scenes, in both apps: `welcome` (six entries: one of each kind, a long name, one non-ASCII), `welcome-many` (100),
  `welcome-first` (none), `welcome-customize`, `welcome-learn`, `welcome-search` (nothing matches). The version differs
  between the apps: give both the same one, or say how the pictures treat it. No caret may blink in a picture.
- `results/part-08.md` to `part-10.md` leave lines to this part: do them or say why not.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the recent entries and the welcome model.
3. Build the three pages; open by click, keys and a dropped folder.
4. Add the scenes `welcome` and `welcome-many`. Then do the milestone's check list yourself in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WelcomeModelTests`, `RecentEntriesTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No recent folders; 100 of them;
  names over 80 characters; A recent folder that is gone; Two folders with the same name.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 2.
- Do not tick README Status: the advisor does after the merge.
