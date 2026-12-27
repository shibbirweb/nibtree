# Part 35: The log and its graph

## Goal

The commit table with graph, labels, filters, search, more commits while scrolling, and the commit menu.

Features begun or continued, not finished: `log` (until part 36).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-34.md`.
- `library-gaps.md`: G18.
- What it must do, in `docs/wiki/`: `usage/History-and-Log.md`, `developer/How-the-Log-Works.md`.
- `src/lib/views/LogView.svelte`, `src/lib/log/LogTable.svelte`, `graph.ts`, `logHistory.svelte.ts`, `logFilter.ts`,
  `commitMenu.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `get_log`, `resolve_revision`, `cherry_pick`, `revert_commit`, `reset_to`, `checkout_commit`.
- Components it is made of: `NDataTable`, `NCommitGraph`, `NRefLabel`, `NSearchField`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the graph, the paging and the filter.
3. Close G18, build the table and its menu.
4. Add the scenes `log` and `log-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add `log` to the panels of the MCP tool `show_panel`.

## Done when

- Tests: `GraphTests`, `LogFilterTests`, `LineMatchTests` from the web tests, new ones for `format.ts`; the log of a
  branch, a file and all branches on the messy demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A repository with no commits; 10
  labels on one commit; More than 24 lanes; The log reloads and the selection stays.
- Every job named under Known facts passes on the PR's last commit.
- G18: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Scroll the log of a large real repository.
- Do not tick README Status: the advisor does after the merge.
