# Part 13 results: the welcome screen

## Check list

"Kit" is a test of `native/Kit` (job K, Linux). "Window" is a test with a real window in `native/App` (job A), "library"
one of `ui/swift` (job L) and "scene" a picture of both apps (jobs A and P), looked at. All jobs passed on `1524932f`.

Projects:

- [x] Workspace files, workspaces and folders in one list, each kind with the last one first: kit.
- [x] Two letters and a color for each, the color that glows in the header once it is open: kit (the entry's id is
  `OpenWorkspace.id` for all three kinds).
- [x] Type to filter by every word, in the name and in the path; nothing matches: kit.
- [x] Escape clears the search: library (`SearchKeysTests`).
- [x] Up, Down, Home, End, also past both ends; Return, Cmd+Return, Delete, Cmd+Backspace, and which of them only work
  while the search is empty: kit, as rules.
- [x] Up, Down, Delete and Return in a real field; a new search starts at the top: window (`WelcomeTests`).
- [ ] The picked row scrolls into view: not checked, by hand.
- [ ] The pointer picks, a list that scrolls under it does not: the rule is checked (library), the rest is by hand.
- [ ] Click opens, Cmd+click opens in a new window: not checked, by hand.
- [x] The menu's items and what each does: window.
- [ ] A right click and "..." open that menu: not checked, by hand.
- [x] The items of the "..." beside the search: window.
- [ ] Open, and the dialogs of macOS: not checked, by hand.
- [x] A folder, several, a workspace file and another file dropped: kit, for what opens and what is said.
- [ ] The drop itself, from Finder: not checked, by hand.
- [x] No recent projects: the greeting with three tiles: scene `welcome-first`.
- [ ] A `state.json` that cannot be read shows its notice, also with an empty list: not checked, by hand.

Customize, Learn, the sidebar:

- [x] A slider's steps apply at once and are written once, at the end of its drag: kit.
- [x] The slider tells that end once: library.
- [ ] Theme, color theme and rounded panels at once: not checked, by hand; the list of themes: window.
- [ ] Documentation and Keyboard Shortcuts, the three links under the sidebar: not checked, by hand.

Edge cases of the plan:

- [x] No recent folders: scene `welcome-first`.
- [x] 100 of them: both apps keep 12 of each kind, so 36 at most: kit; how they look: scene `welcome-many`.
- [x] Names over 80 characters, non-ASCII names: scenes `welcome`, `welcome-small`.
- [x] A recent folder that is gone is told in a toast and stays in the list: kit.
- [x] Two folders with the same name differ by their paths: kit.
- [x] A small window: scene `welcome-small`, window for every page.
- [x] Another window that changes the list changes it here: kit.
- [x] A window that opens a folder at the start shows no search field before it: window.

Compared with the current app's source: the labels "Remove from Recent Projects", "Open Folder in New Window..." and "No
recent project matches" are the same, and so are Cmd+Return, Escape and Cmd+Backspace.

## Done

- Kit: `WelcomeList` (with `WelcomePage`, `WelcomeKey`, `WelcomeEffect`), `DroppedItems`, `RecentEntry.id`,
  `WindowState.forgetRecent`, `SettingsStore.adjust(_:to:)`.
- App: `WelcomeScreen`, `WelcomeProjects`, `WelcomeCustomize`, `WelcomeLearn`, `ColorThemePicker` (for part 52 too),
  `SystemActions` (Finder and the clipboard, which a test can replace). `EditorArea`'s "Open a folder to start" is gone.
- Library: `NSearchField.onKey` with `NFieldKey` (G33), `NStack(maxWidth:)`, `NStack.windowHeight()`,
  `NStack.control(_:)`, `NRow.hearsPointer(onPoint:onContextMenu:)`, `NSlider.onCommit`,
  `NThemeSwatchColors(themeId:)`. A stack that grows and scrolls now gives way when its column is short of room, as in
  CSS. A row alone with no `doubleAction` answers its click at once.
- Scenes `welcome`, `welcome-small`, `welcome-many`, `welcome-first`, `welcome-customize`, `welcome-learn` and
  `welcome-search`. A scene without `folder` is the welcome screen.

## Differences from the current app

- Folders and workspace files can be dropped on the screen: an addition of the plan. Folders go before a workspace file.
- While a window starts with something to open, it stays empty until that is there. There the welcome screen shows
  first.
- In a small window Customize and Learn scroll; there nothing scrolls them (read in its source).
- A slider is saved once at the end of its drag; there, a moment after the last step.
- A pointer that rests does not pick when the list scrolls under it.
- What went wrong with the settings files stands in a banner here too, until part 52.
- "Clone", "Settings", "All settings...", "Open Settings" and "What's New" look the same but do nothing yet: turned off
  they would look different.

## Left

- Clone (part 44), Settings and All settings (52), What's New (63).
- `NInput` does not offer its keys to an owner yet (G33); no screen needs it.
- `results/part-08.md` to `part-10.md`: recent folders are in the header's menu already, and now on the welcome
  screen. Nothing of those lines is left for this part.

## Decisions

- The rows are no lazy ones: there are 36 at most, and a plain stack keeps their true height with larger letters, which
  a virtual list cannot.
- `windowHeight()`, `control`, `onCommit` and `hearsPointer` are methods: a scenario cannot show them.
- The pictures of the current app show version 0.0.0, which the native app says outside of its bundle, and a strip in
  place of the browser's menus.

## By hand

- Hold Down in a long list: the picked row stays in view, and the row under the resting pointer does not take over.
- Click a project, Cmd+click one, right-click one and press its "...".
- Drop on the window: a folder, two folders, a `.nibtree-workspace` file, a text file. Drop a folder on the search field
  too: macOS may type its path there.
- Drag both sliders; look into `~/.nibtree-native/settings.json` before and after letting go.
- Press each theme and color theme; turn Rounded panels off and open a folder.
- Quit with a folder open and start again: no welcome screen flashes. Close Folder: it comes back on Projects.
- Write a mistake into `state.json` while the app is closed: the notice shows.
- Tab through the screen, and listen to it with VoiceOver.

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51870413555 | `feat` commit | F, W | passed |
| 51870413599 | `feat` commit | S | passed: the current app draws the seven new scenes; looked at, light or dark |
| 51870413599 | `feat` commit | K | 323 of 324 tests passed; one test did not wait for the save after reading, fixed |

| 51872132259 | `1b8ad0ad` | L | did not compile: a closure beside `nil` in a `?:` of `NRow`, fixed |
| 51872547376 | `b21d0aee` | L | passed |
| 51872547376 | `b21d0aee` | A | the app's 45 window tests passed; 2 of 325 kit tests failed, fixed |
| 51874727284 | `2d9e1c50` | A, L, P | passed: 325 kit tests, 45 window tests |
| 51878672870 | `1524932f` | A, L, P | passed; the welcome scenes match at 99.8 to 99.99 % |

What the first run on macOS showed, parts 12 and 13, and what was put right:

- A long path made the welcome screen wider than its window: a row counted the whole length of what grows in it
  (`NStackLayout`).
- The end of each line of a long notification was cut off where macOS always shows scroll bars: the text was wrapped for
  the width without one (`NNotificationDetail`, from part 12).
- The search field had the keyboard in the pictures: a window for a picture gives it to nobody now.
- The texts of a question were half a point too low, as it starts at a share of the window's height: it stands on a
  whole pixel now (`NDialogRoom`). Under a prompt's checkbox 1.5 points were missing (`NInlineRoom`). Half a point is
  left: the height of a prompt's buttons, the lower edge of Keyboard Shortcuts, a few rows of the repositories.
- Reading the settings always ended with a save, which could fall into a drag: only what changed meanwhile is saved.

**The macOS jobs A, L and P passed on commit `1524932f`** (run 51878672870; L in its second attempt, as the first got no
runner). Later commits of this part change only files of this folder. The pictures of the seven new scenes of this part
and the six of part 12 were looked at beside the current app's. What differs is what `missing` names, the half
points above, and the width of the space before Katakana.
