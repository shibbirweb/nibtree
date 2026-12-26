# Part 66: Memory use

## Goal

Memory idle, while scrolling and with a 4000-line file open, in both apps, and what grows without need fixed.

Features finished here: `memory`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-65.md`.
- What it must do, in `docs/wiki/`: `usage/Memory-Use.md`, `developer/How-Memory-Is-Measured.md`.
- `results/part-65.md`, `measurements.md`.
- `docs/wiki/developer/How-Memory-Is-Measured.md`, `Measuring-Setting-Memory.md`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The numbers of 2026-10-06 for the current app: 126 MB with little open, 265 MB with files open. Measure again; they
  are old.
- Every picture cache of the library has a limit. Check them with a long session.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Measure: welcome, the messy demo, scrolling a 4000-line file, 20 tabs, a large diff, a terminal after 50 MB, and
   one hour of a scripted session.
3. Fix what does not go back after closing. Look for views and stores that stay alive.
4. Measure each setting's cost for the marks of part 64, and write the table. Clean stop point: after step 2.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `LifetimeTests`: closing a tab, a window and a workspace lets their stores go.
- Tests: The memory of the scripted session at its end is at most 10% above its middle.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Opening and closing the same
  folder 50 times.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- `measurements.md` has a row for each measure, both apps, with the run it came from.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): Use the app for a day and read the memory log.
- Do not tick README Status: the advisor does after the merge.
