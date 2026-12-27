# Part 36: Commit details, commit tabs and merge commits

## Goal

What a commit changed, in the panel and in a tab of its own, against each parent of a merge, with revert of a single
change.

Features finished here: `log`, `merge-commits`, `commit-tabs`, `revert-change`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-35.md`.
- What it must do, in `docs/wiki/`: `usage/History-and-Log.md`, `developer/How-the-Log-Works.md`,
  `usage/Merge-Commits.md`, `developer/How-Merge-Commits-Work.md`, `developer/How-Commit-Tabs-Work.md`,
  `usage/Revert-a-Change.md`, `developer/How-Reverting-a-Change-Works.md`.
- `src/lib/log/CommitDetails.svelte`, `CommitFileList.svelte`, `CommitTab.svelte`, `commitFiles.ts`,
  `commitLoader.svelte.ts`.
- `src/lib/stores/commitTabs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `get_commit_details`, `get_commit_file_diff`, `apply_revision_lines`.
- Components it is made of: `NDescriptionList`, `NTree`, `NDiffView`, `NAvatar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the file list, the loader and the tab's path.
3. Build the details and the tab.
4. Add revert of a change from a commit, and the scene `commit-tab`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tool `show_commit` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and take it out of `later` in
   `ToolDefsTests`.

## Done when

- Tests: `CommitFilesTests`, `CommitTabsTests` from the web tests; a merge commit against both parents.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The first commit; A commit with
  1000 files; A message of 100 lines; A commit that git no longer has.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Open a merge commit in a tab.
- Do not tick README Status: the advisor does after the merge.
