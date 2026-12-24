# Part 27: Navigation Bar, Back and Forward

## Goal

The path of the open file with its popups, in all its places, and moving back and forward through places visited.

Features finished here: `navigation-bar`, `navigation`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-26.md`.
- `library-gaps.md`: G17.
- What it must do, in `docs/wiki/`: `usage/Navigation-Bar.md`, `developer/How-the-Navigation-Bar-Works.md`,
  `usage/Navigation.md`, `developer/How-Navigation-Works.md`.
- `src/lib/navBar/`.
- `src/lib/stores/navHistory.ts`, `navigation.svelte.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NBreadcrumbs`, `NCrumbPopup`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the history and the bar's model.
3. Close G17 and build the bar with its popups.
4. Add the scene `navigation-bar-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `NavHistoryTests`, `NavBarModelTests`, `NavBarViewTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A path of more than 10 levels in
  a narrow window; A place in a file that got shorter; Back across a closed tab.
- Every job named under Known facts passes on the PR's last commit.
- G17: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Click through folders in the popup, then go back.
- Do not tick README Status: the advisor does after the merge.
