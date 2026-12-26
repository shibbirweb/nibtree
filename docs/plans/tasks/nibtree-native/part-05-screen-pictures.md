# Part 5: Pictures of both apps side by side

## Goal

CI draws a screen of the native app and the same screen of the current app on the same demo, and shows them side by
side with a match figure. Every later part adds its screens here.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-04.md`.
- `library-gaps.md`: G08.
- `results/part-04.md`.
- `scripts/ui-test/harness.ts`, `scripts/ui-test/workspace.ts`.
- `ui/swift/scripts/parity/compare.ts`, `ui/swift/scripts/parity/browser.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `scripts/ui-test` already starts the browser version on a demo and drives its page with Playwright; the page is the
  current app's own.
- `ImageRenderer` cannot draw scroll views or AppKit views, so the native side must be a real window's content
  (`cacheDisplay` into a bitmap). Unverified: that this works on GitHub's macOS runners without a screen recording
  permission.
- The first try failed because screens were only compared on one clean demo.
- Prettier covers `src/`, `ui/` and `scripts/` in CI; `native/scripts` must be added to it and to the Vitest run.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) and P (label
  `native-pictures`) on macOS once ready.

## Code

Read 2026-12-25 at part 4's end. Names are fixed; what is inside may change when the compiler says so.

- Part 4 already draws a window for the messy demo in job A (`MessyDemoWindowTests`, artifact `nibtree-native-window`).
  Turn that into scenes; do not keep two ways of taking pictures.
- `native/scenes/<name>.json`: `demo` (`clean` or `messy`), `folder` in it, `width`, `height`, `steps`, and what must
  be there before the picture (`waitFor`, a text). `clean` is `scripts/make-workspace-demo.sh`.
- Steps are few and named, with the same meaning on both sides: `openFolder`, `selectFile`, `fold`, `resize`. Later
  parts add their own. No step posts a system event.
- Native side: `native/App/Sources/NibtreeNative/Pictures.swift`, `--pictures <scenes> <demos> <out>`. A step acts on
  the
  stores and the screen's state, not on pixels. It ends when nothing loads and the picture is the same twice; after 20
  seconds it stops with the scene's name and what still loaded.
- Web side: `native/scripts/pictures.ts` with pure parts in `native/scripts/pictures/*.ts`. Use again
  `scripts/ui-test/workspace.ts` (the server; its folder must become a choice) and from `ui/swift/scripts/parity/`:
  `compare`, `decodePng`, `sideBySidePng`. WebKit, device scale 2, the same size and theme.
- Same on both sides: `HOME` (a new empty one each), the demo folder's path, the time zone and language, no animation,
  no caret. The demos must use fixed commit dates so "2 days ago" agrees; if they do not, set them in the scripts by a
  variable whose default leaves today's output as it is, since `src-tauri/src/git/tests.rs` checks it.
- The current app shows things the native one lacks. Its other panels are closed by its settings file before the start,
  as far as settings go; the rest is said in the scene (`missing`: words for the report), never cut out of the picture.
- The report is one `index.html` with a line for each scene and theme: match, both pictures, their difference and
  `missing`; and the same as a table in the job's summary.
- Job P builds the web page and `nibtree-browser`, takes the native pictures from job A of the same run, and compares.
  The web pictures are cached. As macOS runners are few, try the web side on a Linux job first (WebKit there too, only
  to prove that scenes work, not to compare), so mistakes show without waiting for a Mac.
- Prettier, `svelte-check` or plain TypeScript checks and Vitest must also cover `native/scripts`.
- G08: `NRow` shortens a long name, with its story, test and scenario on both sides if the web's `Row` does it too;
  then the Changes list goes back to it for a repository's heading, with folding and the mark of the active one.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Add `NibtreeNative --pictures <folder>`: opens each scene of `native/scenes/*.json` (demo, folder, steps, size),
   waits until nothing is loading, writes light and dark PNG files.
3. Add `native/scripts/pictures.ts`: the same scenes in the browser version with WebKit, the comparison and one page
   with both pictures. The current app's pictures are cached by the hash of `src/`, `ui/web/` and the demo scripts.
4. Add job P, and the native pictures to job A's artifact.
5. Make the scenes `changes-clean` and `changes-messy`. Fix what they show, G08 (long names) first.
6. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: Vitest, `native/scripts/pictures.test.ts`: reading scenes, pairing files, a missing picture is an error.
- Tests: The match is a number in the report, not a gate: each scene under 99% gets a line in the results file saying
  what differs and why.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A scene that never settles must
  stop with an error; Times such as "2 days ago" must be the same on both sides.
- Every job named under Known facts passes on the PR's last commit.
- G08: closed in `library-gaps.md`, or its rest listed there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Look at the page of paired pictures.
- Do not tick README Status: the advisor does after the merge.
