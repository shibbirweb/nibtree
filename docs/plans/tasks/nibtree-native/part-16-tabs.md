# Part 16: Editor tabs

## Goal

The tab strip over a plain file view: preview and pinned tabs, reorder, wrap, single tab title, limits, close and
reopen, the tab menu, and tabs that come back after a restart.

Features finished here: `tab-strip`, `single-tab-title`.

Features begun or continued, not finished: `editor` (until part 17).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-15.md`.
- `library-gaps.md`: G13.
- What it must do, in `docs/wiki/`: `usage/Pin-Reorder-and-Wrap-Tabs.md`, `developer/How-Tabs-Are-Arranged.md`,
  `usage/Single-Tab-Title.md`, `developer/How-the-Single-Tab-Title-Works.md`, `usage/Editor-and-Tabs.md`,
  `developer/How-the-Editor-Works.md`.
- `src/lib/stores/tabs.ts`, `tabSession.ts`, `closedTabs.ts`, `tabLimit.ts`, `tabHints.ts`, `pseudoTabs.ts`.
- `src/lib/views/EditorTabs.svelte`, `editorTabInfo.ts`, `editorTabMenu.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Tabs of all kinds (files, commits, branches, terminals) live in one list by path; the kinds of later parts must fit
  without a change here.
- Components it is made of: `NTabStrip`, `NEditorTab`, `NMenu`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the tab rules and the session.
3. Close G13 and build the strip with its three looks.
4. Add the scenes `tabs-many`, `tabs-wrapped` and `tabs-single`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `TabsTests`, `TabSessionTests`, `ClosedTabsTests`, `TabLimitTests`, `TabHintsTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: 40 tabs with long names; Two
  files with the same name in two repositories; Closing with unsaved changes; A tab whose file was renamed or deleted
  outside.
- Every job named under Known facts passes on the PR's last commit.
- G13: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Drag tabs in one row and across wrapped rows.
- Do not tick README Status: the advisor does after the merge.
