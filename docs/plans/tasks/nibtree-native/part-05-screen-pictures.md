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

To be written just before this part starts.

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
