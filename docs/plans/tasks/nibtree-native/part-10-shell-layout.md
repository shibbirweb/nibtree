# Part 10: Header, activity bars and panels

## Goal

The window's frame as in the current app: header with its pickers, both activity bars and their positions, side
panels, the bottom panel, flat and rounded looks, all remembered.

Features finished here: `activity-bar-positions`, `rounded-panels`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-09.md`.
- `library-gaps.md`: G09, G11.
- What it must do, in `docs/wiki/`: `usage/Activity-Bars.md`, `developer/How-Activity-Bar-Positions-Work.md`,
  `usage/Rounded-Panels.md`, `developer/How-Rounded-Panels-Work.md`.
- `src/lib/views/Header.svelte`.
- `src/lib/views/activityItems.svelte.ts`, `ActivityBar.svelte`, `RightActivityBar.svelte`.
- `src/lib/stores/sidePanels.ts`, `src/lib/stores/projectTint.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NAppShell`, `NAppHeader`, `NActivityBar`, `NLayoutIcon`, `NResizeHandle`, `NMenuButton`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Close G09 and G11 in the library.
3. Build the header, the bars with their menu and badges, and the panel sizes.
4. Add the scenes `shell-flat`, `shell-rounded` and `shell-narrow`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SidePanelsTests`, `ProjectTintTests` from the web tests; the panel sizes survive a restart.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The smallest window, 960 x 600;
  Every bar position with every panel; A long repository and branch name; Full screen, where the window buttons go
  away.
- Every job named under Known facts passes on the PR's last commit.
- G09, G11: closed in `library-gaps.md`, or each one's rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Drag the edges, move the bars, switch the look.
- Do not tick README Status: the advisor does after the merge.
