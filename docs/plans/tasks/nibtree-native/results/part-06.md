# Part 6 results: settings store and color themes

## Check list

"Both" is a test of the kit and one of the current app on the same file (jobs K and F), "fake" a kit test against a
core the test plays, "real" one on the Rust core and its files (job K), "window" a test in job A and "library" one in
job L. A and L run on macOS, which this part did not wait for.

- [x] All 123 preferences have the current app's defaults, words and ranges: both.
- [x] Every key of `state.json` too, but the four of later parts: both.
- [x] Values of the wrong type, out of range, old names, a file that is no object, non-ASCII keys: both.
- [x] A theme that does not exist, or one of the other mode, gives the default: both.
- [x] Keys nobody knows come back when the file is written, with whole numbers whole: both, real.
- [x] Only what changed is written, once for changes close together: fake, real.
- [x] Two windows change different settings at once: real, both are in the file and in both windows.
- [x] A panel's width in one window does not move the other's: fake, real.
- [x] A broken file is not written to, says so, and can be read again or reset: fake, real.
- [x] An empty file is as good as none: real.
- [x] A full disk is told once, and the change goes with the next save: fake.
- [x] A slow core: a change made before it answers stays, and nothing is written before that: fake.
- [x] The window opens in its theme, follows another window, and saves when it closes at once: window.
- [x] A core that never answers: the window shows after a second with the defaults: window.
- [ ] The code font and interface size reach everything on the screen: library, window.
- [x] Other themes and fonts beside the current app, light and dark: scenes `theme-other` and `fonts-other`, looked at
  in part 8 ("macOS run").
- [ ] Lines at the edges, a hover and a selected row in High Contrast Dark: not checked. The row and the lines are in
  `theme-other-dark`; no scene can hover, so that is by hand.
- [x] The current app itself with other themes and with a font size of 16: scenes, two of the four pictures looked at.
- [ ] macOS changes between light and dark while the app runs: not checked, by hand.

## Done

- `native/Kit/Sources/NibtreeKit/Settings/`: `preferences[Preferences.wordWrap]` reads and sets a key. A key is one
  line: its name, default and check (`SettingKey`). `WindowState` is `state.json`.
- `Stores/SettingsStore.swift`: one for each window. `set(_:to:)` for a preference, `update { }` for the state.
- `Fixtures/settings-cases.json` and `state-cases.json` hold defaults, words, themes and cases. The Vitest test
  `settingsCases.test.ts` fails when the current app gets a key, a word or a theme they lack.
- `NTypography.use(codeFont:uiSize:)` in the library: fonts for every window, applied at once. A view that measured
  words is made again, a palette with other fonts is another one, and the caches are emptied.
- Scenes take `settings`; each picture gets a settings folder of its own, never the one of who runs it.
- First, as asked: a selected `NFileRow` shows its buttons, with a scenario and tests.

## What the interface font size changes in the current app

Only words without a size of their own follow it (`--ui-size` on the page): names in file lists, trees and tables,
buttons, menus, tabs, fields, choices, notices, empty states, and Markdown pages, one point larger. Everything in a
`Text`, and small words such as folders, hints, badges and the status bar, keep their size between 11 and 16. So do
rows and buttons, which only get wider. The library does the same now. So the setting's hint, "Menus, lists and
buttons.", is right, and part 6's "interface scale" does not exist.

## Differences from the current app

- On the very first start the current app writes every setting with the first change; this one only the change. There, a
  second window open since that start keeps its old values and writes them back over the first one's: a bug not copied.
- What cannot be read or saved is told in a banner until it is closed. Notifications come in part 12.
- A value set in the app is checked at once, as it would be when it is read again.
- Nothing is taken over from the browser storage of old versions, which this app never had.

## Left

- `keybindings` (part 9), `commitTemplates` (29), `aiAgentCommands` (58), `activityLayout` (10), `openTabs` (16),
  `recentFileLists` (25) and `commitMessages` (29) are kept as they are in the file. Part 10 also moves an open panel
  to the side of its icon when a file says otherwise.
- Size, line height, weight and ligatures of code are read and kept, and used from part 17 on.
- Read jobs A, L and P on macOS: see "macOS run" below.

## macOS run (read in part 7)

Run 51824300748. **No picture of `theme-other` or `fonts-other` from the native app exists to look at, and the window
and library tests of this part have not run on macOS.**

- A: ended by its limit of 60 minutes in "Build and test the kit", so no app was built. The kit compiled on macOS, and
  58 of 120 tests passed in the first tenth of a second. Then everything stood still: all tests on the main actor, and
  all others, also old ones without any waiting. Even the time limits of the tests did not end them.
- So the main thread and the thread pool were blocked together, while the core started. It is no single test of this
  part. The cause is **not found**: the log has no stacks, and it may not happen each time (part 5's run passed).
- L: cancelled, "not acquired by Runner". P: did not run, as it needs A.

**Read in part 8:** the tests did not stand still for the core. One test waited without an end, and the log was cut off
where the last block of lines ended (`part-08.md`). So "the main thread and the thread pool were blocked" was wrong.

Part 7's run 51832739423 has this part's window tests (passed) and pictures. Looked at beside the current app's, both
drawn on macOS:

- `theme-other` (96.86% light, 95.69% dark): the colors of the background, panel, lines, words, letters of the changes,
  counts, the active repository's mark and the selected row are the current app's, in Solarized Light and High
  Contrast Dark. In High Contrast Dark every line is there, as thick and as bright.
- `fonts-other` (95.97%, 93.35%): file and group names are larger and equally large in both, folders and counts stay
  small in both, and the letters of the changes are in Courier New in both.
- What differs is in the scenes' `missing`: the header's buttons, the branch and buttons in a repository's row, the
  selected row's own buttons, the banner of the merge, the diff, and 2 to 6 points between the groups (G29).

The library's own tests of this part (job L) have still not run on macOS. Part 8 changes `ui/swift`, so its run has
them.

Part 7 gave the step a limit of 15 minutes. After 5 minutes it prints where each thread stands (`sample`). The steps
after it still run, so the pictures are drawn all the same.

## Decisions

- The keys are values (`Preferences.theme`), not properties, so name, default and check stand in one place.
- One code font and interface size for the whole program, as windows share the settings anyway.
- `SettingKey`, not `PreferenceKey`: SwiftUI has one.

## Open questions

- The current app reads `activeRepoAuto` but never writes it, so turning Auto off in the repository picker is forgotten
  at the next start. Copied, as the files must stay equal. Fix it in the current app, with the first start above?
  Recommended: yes, in a pull request of its own.
- A selected row of the Changes list under the pointer: the web gives it the hover color while the list has no focus,
  `NFileRow` the selected one. Seen in the code only. Recommended: look at it in part 28.

## By hand

- Write `"darkColorTheme": "dracula"` into `~/.nibtree-native/settings.json` while the app runs. It shows after a
  restart, as in the current app.
- Take the last `}` out of the file and start the app: the banner shows, and the file stays as it is.
- Switch macOS between light and dark.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51823328700 | `53ae7fb5`, draft | K, S | passed: 129 kit tests, 16 pictures of the current app |
| 51823328750 | `53ae7fb5`, draft | F, W | passed |
| 51813434464 | part 5, `757b4ebe` | L | passed: its change of `NAppShell` broke nothing. RM had no runner yet |

After it only the scene `theme-other` changed, so that its selected row is on the screen. The runs of the last commit,
and macOS, are on pull request 279.
