# Part 13: Welcome screen

## Goal

The start page with recent folders and workspaces, search, Open, Clone (its dialog comes in part 44) and the quick
settings.

Features finished here: `welcome-screen`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-12.md`.
- What it must do, in `docs/wiki/`: `usage/Welcome-Screen.md`, `developer/How-the-Welcome-Screen-Works.md`.
- `src/lib/views/Welcome.svelte`, `src/lib/views/welcome/`.
- `src/lib/views/welcomeModel.ts`, `recentEntries.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NTile`, `NSearchField`, `NListRegion`, `NThemeSwatch`, `NLogo`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 2).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the recent entries and the welcome model.
3. Build the three pages; open by click, keys and a dropped folder.
4. Add the scenes `welcome` and `welcome-many`. Then do the milestone's check list yourself in the pictures.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WelcomeModelTests`, `RecentEntriesTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No recent folders; 100 of them;
  names over 80 characters; A recent folder that is gone; Two folders with the same name.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 2.
- Do not tick README Status: the advisor does after the merge.
