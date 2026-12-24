# Part 25: Search Everywhere: files and actions

## Goal

The popup with its tabs, Go to File over the whole workspace, actions, recent files and `:` for a line. Text and
symbols come in part 26.

Features begun or continued, not finished: `search-everywhere` (until part 26), `recent-files` (until part 26).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-24.md`.
- What it must do, in `docs/wiki/`: `usage/Search-Everywhere.md`, `developer/How-Search-Everywhere-Works.md`,
  `usage/Recent-Files.md`, `developer/How-Recent-Files-Work.md`.
- `src/lib/quickOpen/`.
- `src/lib/search/fileSearchModel.ts`, `popupRows.ts`, `searchTabs.ts`, `doubleShift.ts`.
- `src/lib/recentFiles/`, `src/lib/stores/recentFiles.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The first try searched only the active repository, and long names pushed its rows out of the popup. Both are checks
  here.
- Commands it uses: `file_search_open`, `file_search_query`, `file_search_close`.
- Components it is made of: `NCommandPalette`, `NPaletteRow`, `NTabs`, `NHighlightText`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the models and the double Shift.
3. Build the popup and Recent Files.
4. Add the scenes `search-files-messy` and `recent-files`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `QuickOpenModelTests`, `QuickOpenItemsTests`, `FileSearchModelTests`, `PopupRowsTests`, `SearchTabsTests`,
  `DoubleShiftTests`, `RecentFilesModelTests`, `FuzzyTests` from the web tests; a file of the nested repository is
  found and opens.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Names over 80 characters; Arrow
  keys past both ends, Page Up and Down; Typing faster than the answers come; No results.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Find files in every repository of the demo.
- Do not tick README Status: the advisor does after the merge.
