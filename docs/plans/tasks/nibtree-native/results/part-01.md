# Part 1 results: packages, CI and an empty window

## Check list

- [x] Download the app from a run and unpack it: `gh run download` and `ditto` on the laptop, signature valid, no
  download mark; the same unpacking in job A (run 51673626067).
- [x] The packed app starts: job A ran it with `--check`, which makes the window without showing it, and got `ok`.
- [x] Light and dark: `MainScreenTests` reads the color of the screen's corner in both (job A).
- [x] The window's first and smallest size: `MainScreenTests` reads both, in both appearances (job A).
- [ ] See the empty window with "Open a folder to start": not checked, no picture was taken or looked at.
- [ ] Move, resize, minimize and close it, quit with the menu and its keys: not checked, by hand for the owner.
- [ ] Job A fails on a Swift error and on a warning: not checked. The commit that breaks both was pushed (`b2429cde`),
  but its macOS job was still queued when the owner's new rule came, and taking it back cancelled it.

Long text, many items, repositories, changes on disk and keys past the ends: nothing to try yet, the window is empty.

## Done

- `native/Kit` (`AppInfo`) and `native/App` (`MainScreen`, `MainWindow`, the program with a small menu and `--check`).
- `native/scripts/build-app.sh`: the release app, 16 MB, 5 MB zipped.
- `native.yml` with jobs C, K, A, L and R. `ci.yml` and four other workflows skip parts of this plan.
- A draft started no macOS job, and no Rust, browser, installer or package job (runs 51672850859 and 51672850870).
- Linux has Swift 6.4.3 and macOS 6.3.3, so no container is needed.

## Left

- Only macOS can prove these: the last commit's own job A (its app code is the same as in run 51673626067, which
  passed), and that job A fails on an error and on a warning. The first real compile error of a later part shows the
  first; for the warning, look for `-warnings-as-errors` turning one into an error.
- Jobs L and R have never run: nothing in `ui/swift` or `src-tauri` changed. The first part that touches them tries
  them (part 2 for R).

## Decisions

- L and R skip PRs into `develop`: `ci.yml` runs the same there.
- L matches the scenarios of components whose own files changed. A changed shared file (theme, tokens) gives a warning
  on the run and is left to the milestone's full match, which takes three runners.
- Closing the last window ends the app, as in the current app. Part 7 may change it.
- 2026-12-25, the owner through the advisor: Linux and Windows gate a merge, nobody waits for macOS. `ci.md` says so
  now. README D6 ("no part merges uncompiled") no longer holds and is the advisor's to change.

## Files

`native/`, `.github/workflows/native.yml`, `ci.yml`, `macos-app.yml`, `browser.yml`, `linux-packages.yml`,
`windows-installer.yml`, `scripts/swiftTouched.ts` with its test, `scripts/swift-touched.ts`, `.gitignore`, `ci.md`.

## Open questions

- Once the workflow is in `develop`, every ready PR into `develop` costs a macOS job (A), also one that changes nothing
  native. Skip it for those? Recommended: yes, before the first milestone.

## By hand

For the owner, with the lines at the end of `ci.md`: download, open, move and close the empty window.

## CI runs

| Run | Commit | Job | Result | Time |
|---|---|---|---|---|
| 51672850870 | `696b1d19`, draft | C | passed | 7 s |
| 51672850870 | `696b1d19`, draft | K | passed | 31 s |
| 51672850859 | `696b1d19`, draft | F | passed | 52 s |
| 51672850859 | `696b1d19`, draft | W | passed | 1 min 23 s |
| 51673626067 | `696b1d19`, ready | K | passed | 41 s |
| 51673626067 | `696b1d19`, ready | A | passed | 5 min 38 s: build 90 s, tests 10 s, release 3 min 36 s |
| 51674520337 | `b2429cde`, broken on purpose | A | cancelled while queued | |

Free space: 86 GB on Linux. On macOS 96 GB before the build and 95 GB after it.
