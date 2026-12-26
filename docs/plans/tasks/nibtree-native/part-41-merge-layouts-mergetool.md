# Part 41: Merge layouts and git mergetool

## Goal

The stacked layouts and the app started by `git mergetool`, with the exit code git trusts.

Features finished here: `merge-tool`, `mergetool`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-40.md`.
- What it must do, in `docs/wiki/`: `usage/Merge-Tool.md`, `developer/How-the-Merge-Tool-Works.md`,
  `usage/Git-Mergetool.md`, `developer/How-Mergetool-Mode-Works.md`.
- `src/lib/merge/mergeLayout.ts`, `mergeScroll.ts`, `mergeRibbons.ts`, `MergeToolApp.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Exit code 0 only after Save, else 1 (`src-tauri/src/lib.rs`, `mergetool_exit_code`). A second copy of the app must
  start beside the running one.
- Commands it uses: `get_launch_mode`, `load_mergetool`, `save_mergetool`, `cancel_mergetool`.
- Components it is made of: `NMergeStackFrame`, `NMergeView`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the layouts and build the stacked ones.
3. Start with `merge BASE LOCAL REMOTE MERGED`: one window, no workspace, no session.
4. Check it from job A with `git mergetool` on the demo.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `MergeLayoutTests` from the web tests; job A runs `git mergetool` with a scripted save and a scripted cancel,
  and reads the exit codes.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The app is already running; The
  window is closed without saving; A path with spaces; An empty base file.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Set the app as git's merge tool and use it.
- Do not tick README Status: the advisor does after the merge.
