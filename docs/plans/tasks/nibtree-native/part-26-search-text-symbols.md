# Part 26: Find in Files, symbols and replace in files

## Goal

The Text, Classes and Symbols tabs, results as they stream in, and Replace in Files with its preview.

Features finished here: `search-everywhere`, `recent-files`, `find-replace`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-25.md`.
- What it must do, in `docs/wiki/`: `usage/Search-Everywhere.md`, `developer/How-Search-Everywhere-Works.md`,
  `usage/Recent-Files.md`, `developer/How-Recent-Files-Work.md`, `usage/Find-and-Replace.md`,
  `developer/How-Find-and-Replace-Works.md`.
- `src/lib/search/FileSearch.svelte`, `searchQueries.svelte.ts`, `textSearchModel.ts`, `symbolSearchModel.ts`,
  `searchReplace.svelte.ts`, `replaceModel.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `text_search`, `text_search_cancel`, `symbol_search_open`, `symbol_search_query`,
  `document_symbols`, `replace_in_files`, `replace_in_files_cancel`.
- Components it is made of: `NCommandPalette`, `NVirtualList`, `NCheckbox`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

**Left by part 25**: `SearchTab.shown` is the list of tabs, to which the three others go. `SearchTexts.placeholder` says
"Search files by name" for All until it finds classes and symbols too. `QuickOpenMode` has no "@" and "#" yet, which
its help lists by itself. `StorePlayer+Search.swift` plays the core for the tests.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the models and the streams: a new search ends the old one.
3. Build the results with previews, and replace with exclusions.
4. Add the scene `search-text`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `TextSearchModelTests`, `SymbolSearchModelTests`, `ReplaceModelTests`, `SearchTextsTests`, `CountLabelTests`
  from the web tests; a search over the messy demo ends and can be stopped.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Thousands of matches; A match in
  a line of 10,000 characters; Replace in a file with unsaved edits; A file changed between the search and the
  replace.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Replace a word in several files, then undo it in git.
- Do not tick README Status: the advisor does after the merge.
