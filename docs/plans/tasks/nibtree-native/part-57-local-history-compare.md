# Part 57: Local History and comparing files

## Goal

Two things the current app has without a feature entry of their own: Local History, and comparing any two files.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-56.md`.
- `src/lib/localHistory/`.
- `src/lib/compare/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `local_history_configure`, `local_history_record`, `local_history_list`, `local_history_diff`,
  `local_history_restore`, `local_history_deleted`, `local_history_usage`, `local_history_clear`, `compare_files`.
- Components it is made of: `NDialog`, `NDataTable`, `NDiffView`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 6).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the two models.
3. Build the history dialog, with deleted files, and the compare tab.
4. Go through the milestone's list in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: `LocalHistoryModelTests`, `CompareSelectionTests`, `CompareTabsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A file deleted and made again;
  History switched off; Comparing files of two repositories.
- Every job named under Known facts passes on the PR's last commit.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 6.
- Do not tick README Status: the advisor does after the merge.
