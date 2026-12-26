# Part 5 results: pictures of both apps side by side

## Check list

"Kit" is a test of `native/Kit` in job K, "Vitest" one in job F, "scenes" job S on Linux. macOS is jobs A, L, P and RM.

- [x] Six scenes of the current app, light and dark, clean and messy, large and at the smallest size: scenes.
- [x] A scene that never settles stops with an error that says what still loaded: kit and Vitest, on both sides.
- [x] A missing picture, and one that no scene asked for, is an error: Vitest.
- [x] Every scene file is read by both sides; an unknown step or word is an error: kit and Vitest.
- [x] Every commit of both demos has one date, so "2 days ago" agrees: `make-demos.sh` stops when one has another.
- [ ] The same words for a time in both apps: not checked, no native screen shows a time yet.
- [x] A repository folds, its files cannot be selected then, one alone never folds: kit.
- [x] The arrow keys stop at both ends, also beside folded repositories: kit.
- [x] A deleted open folder, and a deleted repository in it, are noticed when the window becomes active: kit.
- [ ] The native pictures, the page with both, and every match: macOS, see Left.
- [x] `NRow` shortens a long name like the web: job L, `row-long-names` matches 99.71%, 99.65% at the same spot.
- [x] A folder made together with its `.git` in one step shows up: job A, `repositoryInOneStep`.
- [x] A new folder that is deleted is told of at once: jobs A and RM, one run (see below).
- [ ] A click on a repository's heading, its hover button and the tooltip: not checked, by hand.

## Done

- `native/scenes`: `changes-clean`, `changes-messy`, `changes-messy-small`, `changes-selected`, `long-repository-name`,
  `no-repository`. How to write one is in `ci.md`.
- `NibtreeNative --pictures <scenes> <demos> <out>`: real windows, drawn by their own views at two pixels for a point.
  Needs no permission to record the screen.
- `native/scripts/pictures.ts`: `web` draws the current app, `compare` writes the page. `make-demos.sh` makes both
  demos.
- Jobs S (new, not in the plan's list) and P; job A draws the scenes. Prettier, TypeScript and Vitest cover the scripts.
- G08 for `NRow`. The Changes list uses it for a repository: folding, the mark of the active one, the count in a badge.
- `ChangesStore` in the kit holds what is folded and selected, for the list and for the scenes.

## Part 4 on macOS

- Run 51691272146: `folderGone` failed, and the library check stopped at the prop `lazy` of `NListRegion`.
- Run 51693264881: the library job passed. `lazy()` is a modifier now, like `control(_:)`, as `ImageRenderer` cannot
  draw
  a scroll view, the check wants every prop of `init` in a picture, and its script has no list of exceptions.
  `ListRegionTests` checks it. The app was built, listed the messy demo as git does, and its window tests passed.
  `folderGone` and `repositoryOnDisk` failed: a deleted folder was not noticed.
- Cause, read in the code of `notify-debouncer-full` 0.7.0: "created" and "removed" for one folder close together are
  taken for nothing, and every event below the folder is dropped with them (`push_remove_event`). Assumed: that macOS
  sends both for a folder that is only seconds old. The Rust test `the_end_of_a_new_folder_is_told` prints every raw
  event with its bytes, what the library makes of them and what we make of them (lines `WATCH` in job RM).
- What run 51808569646 showed: macOS did send "created", "removed" and "modified" together for a deleted file. It did so
  for none of the four deleted folders, and the library alone told of all four. So the cause is likely, not proven: the
  case that failed did not come up again. The paths have the same bytes when made and deleted, so accents are not it.
  All tests of deleted folders passed in this run, where `folderGone` had failed in both runs before the fix.
- Fix, also for the current app on macOS: `src-tauri/src/watch_events.rs` leaves out a "created" whose path is gone.
  Linux and Windows use the same watcher as before.
- Besides, `windowBecameActive` looks whether folders and repositories are still there, for what no watcher tells.
- A failed test in job A no longer hides the pictures and the app; the job still fails.

The six window pictures of that run, beside the current app's:

- Header, list, status bar, colors and long names in the header are right. The CI screen is smaller than the window,
  which shrank to 1024 points: picture windows keep their size now.
- In `no-repository` the line at the right edge of the panel was missing. The twelve pictures of run 51808569646 showed
  it in every scene but the one that changes the window's size: `NAppShell` drew its lines from the places of the layout
  before. It works them out from its plan now. Test: `lineOfLaterPanel`.
- They also showed the editor area in the panel's color in dark. It has the editor's color now. The header, the panel
  and
  the status bar have exactly the current app's colors, light and dark.
- The window buttons are in no picture, as they are not in the window's content.

## Left

- Read jobs A, L, P and RM, and write a line here for each scene under 99%: what differs and why.
- What the native app does not have in a scene is in its `missing`, and is shown on the page.
- Only macOS can prove: the size and sharpness of the pictures (the window claims two pixels for a point), and that
  colors are the same in both.

## The first comparison on macOS (run 51813434464, `757b4ebe`, read by the advisor)

| Scene | Light | Dark |
|---|---|---|
| `changes-clean` | 96.36% | 93.73% |
| `changes-messy` | 96.40% | 93.78% |
| `changes-messy-small` | 93.85% | 91.11% |
| `changes-selected` | 96.67% | 96.39% |
| `long-repository-name` | 96.26% | 96.71% |
| `no-repository` | 98.59% | 98.67% |

- Looked at three of the twelve: `changes-messy-small` dark, `changes-selected` and `long-repository-name` light. What
  both apps show at the same place has no difference. The rest is in each scene's `missing`, or moved by it.
- Jobs A, K, S, P, R on Linux and Windows passed on that commit. L and RM had no runner yet; both passed on `87673b19`,
  but `NAppShell` changed after it, so L is still to be read.
- Seen in the current app, not fixed: in a narrow Changes panel the name of a repository that is merging shrinks to one
  letter beside its buttons, and the "Commit to" pick runs over the panel's edge.

## Decisions

- The current app is its browser version with the desktop app's header: the row of menus is hidden and there is room for
  the window buttons. Else everything would sit lower than in the native app. Said on the page.
- Rounded panels and the project color are off, as the native app has neither yet (parts 6, 10).
- `waitFor` is looked for in the words the stores show (`shownWords`), not on the pixels.
- The pictures' label must be there before `gh pr ready`; a label alone starts no run, as that would cancel one.

## Files

`native/scenes/`, `native/scripts/`, `native/App/Sources/`, `native/Kit/Sources/NibtreeKit/{Rules,Stores}/`,
`ui/swift/Sources/NibtreeUI/Layout/NRowLayout.swift`, `src-tauri/src/watch_events.rs`, `scripts/ui-test/server.ts`,
`.github/workflows/native.yml`.

## Open questions

- The fix for deleted folders reaches the current app with the next merge into `develop`. Send it earlier as its own
  pull
  request? Recommended: only if a beta is planned before that.

## By hand

- Open `index.html` of the artifact `native-screen-pictures` (`gh run download <run> -n native-screen-pictures`).
- Click a repository's heading, and the button that shows on it under the pointer.
- Delete a cloned repository in Finder while its folder is open.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51693264881 | `c0279fe6`, ready | L, A | L passed; A: two kit tests failed, the rest passed |
| 51695938025 | `5c058a8d`, draft | K, S | K: a wrong number in a new test; S: 9 of 12 pictures |
| 51808569646 | `87673b19`, ready | A, L, RM, K, S, R | passed, 12 native pictures at the right size |
| 51808569646 | `87673b19`, ready | P | got no runner, started again |
| 51807241030 | draft | K, S, R | passed, 12 pictures |

F and W passed on each push. The runs of the last commit are on pull request 276.
