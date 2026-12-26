# Part 64: Memory readout and log

## Goal

The status bar's memory number with its details, the memory log, and the marks in Settings with numbers measured on
the native app.

Features begun or continued, not finished: `memory` (until part 66).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-63.md`.
- What it must do, in `docs/wiki/`: `usage/Memory-Use.md`, `developer/How-Memory-Is-Measured.md`.
- `src/lib/views/MemoryStatus.svelte`, `src/lib/debug/memoryEvents.ts`, `memoryLog.svelte.ts`.
- `src/lib/views/settings/memoryCost.ts`, `MemoryFlag.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `src-tauri/src/memory.rs` adds up the app and the web view's helpers. The native app is one process, plus its
  terminals.
- The "+N MB" marks were measured on the web app. They would be wrong here, so they stay hidden until part 66 measures
  them.
- Commands it uses: `memory_usage`, `memory_log_configure`, `memory_log_event`.
- Components it is made of: `NStatusItem`, `NPopover`, `NMeter`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 7).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Build the readout, its details with terminals, and the log.
3. Put the marks behind a table that is empty for now.
4. Go through the milestone's list in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `MemoryEventsTests`, `MemoryCostTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Many terminals; The app started
  from a terminal.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 7.
- Do not tick README Status: the advisor does after the merge.
