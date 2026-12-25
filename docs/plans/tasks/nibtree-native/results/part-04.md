# Part 4 results: a window that opens a real repository

## Check list

"Fake" is a test against a core the test plays (`WorkspaceStoreOrderTests`), "real" one against the Rust core
(`WorkspaceStoreTests`), "rule" one of a pure rule (`Rules/`). All of them ran in job K, on Linux. "Window" is a test or
a step of job A, which only macOS runs: **not checked yet**, its result had not arrived when this part ended.

- [x] A folder's repositories, in order, the ones inside others on their own: real, all 11 of the messy demo.
- [x] As many changes in each as `git status` counts: real, the whole demo.
- [x] A file written on disk shows up, and goes when it is deleted: real.
- [x] A repository made in the open folder shows up, and goes when it is deleted: real.
- [x] No repository in the folder: real.
- [x] A repository in a merge, with no commits, and with a detached HEAD: real.
- [x] A folder removed while it is open: real, the store says so by itself.
- [x] A folder that is not there, and a file instead of a folder: real; what was open stays: fake.
- [x] Another folder opened while the first one is read, and a window closed meanwhile: fake, late answers are dropped.
- [x] Many repositories: fake, four statuses at once and never two of one repository.
- [x] The active repository changes, and goes away: real and fake.
- [x] The arrow keys stop at both ends; a selected file that goes away selects its neighbor: rule.
- [x] A folded group; more than three clean repositories start folded: rule.
- [ ] The window with the messy demo, light and dark, and at its smallest size: window, with pictures.
- [ ] Long names in the header and the list: window, picture `messy-demo-*-small-long-name`.
- [ ] A folder without a repository, and the message of one that is gone: window, two pictures.
- [ ] The window buttons' place, also after a new size: window.
- [ ] The packed app opens the messy demo (`--check <folder>`) and counts what `git status` counts: window.
- [ ] A long list makes only the rows near it: `ListRegionTests` in job L, which also runs only on macOS.
- [ ] A click on a row, the arrow keys, folding, the tooltips, File > Open Folder: not checked, by hand.
- [ ] Moving the window by the header, its double click, full screen: not checked, by hand (G10).
- [ ] Quitting ends the core off the main thread: not checked, by hand; job A only ends it through `--check`.

## Done

- `native/Kit`: `Stores/WorkspaceStore` (opening, reading, watching, problems) and `Rules/`: refresh plan, sections,
  selection, the flat rows of the list, words, paths, the folder on the command line. New command `unwatchWorkspace`.
- `native/App`: header, Changes list, editor area without editors, status bar, a banner for problems, the window
  buttons, File > Open Folder... with Cmd+O, `--check <folder>`.
- `ui/swift`: `NListRegion(lazy:)`, with its story and test. It has no scenario: a picture cannot show it.
- Job A keeps pictures of the window as `nibtree-native-window` and tries the packed app on the messy demo.
- Labels compared with the current app's source: "HEAD detached at", "No branch", "No Changes", "Reading changes 2 of
  5". Keys: Up, Down, Cmd+M and Cmd+Q are the same; Cmd+O and Cmd+W are not, see below.

## Left

- Read the macOS run (jobs A and L) and look at its six pictures, then write the run id in `milestones.md`.
- Where it differs from the current app until a later part:
  - Cmd+O opens a folder. In the current app it is Go to Class..., and Open Folder... has no key (part 9).
  - Cmd+W closes the window. In the current app it closes a tab (part 16).
  - A repository's heading in the list is an `NSectionTitle`, without folding or the mark of the active one, because
    `NRow` does not shorten a long name (G08, part 5). Its button to make it the active one always shows (part 28).
  - The list has no room between its sections (G29, part 28).
  - The folder in the header opens the folder dialog at once; the repository and the branch are plain text (part 8).
  - "No changes in 5 repositories" waits until all were read; the current app says it while it still reads.
  - A status that cannot be read shows a banner for every repository, not only for the active one.
  - A folder that is gone shows a banner; the current app stays silent until someone scans by hand.
- Part 7: a new window title may put the window buttons back in AppKit's place: call `WindowButtons.place()` after it.

## Decisions

- The list is flat (`ChangeRow`), and lazy by a new prop of the library, because a child that holds many rows makes all
  of them.
- The folder is watched before its first status is read, so no change between the two is missed.
- A refresh also looks for repositories again, so that it notices a folder that is gone.
- `problems` holds one entry for each thing that failed. The banner shows the cause before what follows from it.

## Files

`native/Kit/Sources/NibtreeKit/` (`Rules/`, `Stores/`), `native/Kit/Tests/NibtreeKitTests/` (`Rules/`, `Stores/`,
`Support/`), `native/App/`, `ui/swift/Sources/NibtreeUI/Components/NListRegion.swift`, `.github/workflows/native.yml`.

## Open questions

- Keep Cmd+O for Open Folder... until part 9? Recommended: yes, there is no Go to Class... yet.

- Read from the code, not tried on its own: on Linux the watcher (`src-tauri/src/watcher.rs`) can miss a repository that
  is made together with its folder, a clone for example, because a new folder is watched a moment after it was made. The
  current app on Linux would then need Scan for Repositories. Look at it as a separate issue? Recommended: yes.

## By hand

Milestone 1 in `milestones.md`. Also: click rows and use the arrow keys, fold groups, quit with Cmd+Q while a large
folder opens.

## CI runs

| Run | Commit | Job | Result | Time |
|---|---|---|---|---|
| 51688465716 | `1daacadb`, draft | K | failed: one test expression did not compile | |
| 51688945468 | `869db161`, draft | K | passed, 78 Swift tests, none skipped | 2 min 42 s |
| 51689532466 | `d294dd20`, draft | K | failed: the test of a new repository, see below | 2 min 1 s |
| 51690081606 | `6815a31d`, draft | K | failed: the same test, so the first fix was the wrong one | |
| 51688945520 | `869db161`, draft | F, W | passed | |

Earlier macOS runs, both read before the last push: part 2's (51683345793) and part 3's (51686790404) passed. So the
core links on a Mac, and the kit and the messy demo work there.

The test made a new folder and its `.git` in one step, and the core missed the `.git` in two of four runs on Linux. The
test now makes the folder before it is watched.

The last commits change that test only, no code of the kit or the app. Their runs, and jobs A and L, are on the pull
request (#275).
