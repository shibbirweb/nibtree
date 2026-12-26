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

Read 2026-12-26 at part 9's end. Names are fixed; what is inside may change when the compiler says so.

- **First:** part 9 was never compiled on macOS before it merged (its PR 282: jobs A, L, P). Read them, fix what they
  show in a commit of its own, and write it into `results/part-09.md`. Job L there also proves the fonts of part 6.
- `native/Kit/Sources/NibtreeKit/Rules/`: `ActivityLayout.swift` (`ui/web/src/lib/logic/activityLayout.ts`),
  `SidePanels.swift` (`sidePanels.ts`, with `PanelSlots`), `ActivityItems.swift` (icon, words, badge, dot and the menu
  of `activityItems.svelte.ts` as data) and `ProjectTint.swift` with `badgeColor` of `welcomeModel.ts`. The color of a
  project must be the current app's for the same id: take the web's own results as test cases.
- `activityLayout` is the last key of `state-cases.json` that nobody checks: read it with `normalizeActivityLayout`,
  move open panels to the side of their icon as `parseState` does (`followLayout`), take it off the `later` list.
- What is open belongs to the window: `WindowState` holds `leftPanel`, `rightPanel`, `explorerOpen`, the sizes and the
  two bars. A drag changes the size on the screen only; `oncommit` saves it once. A test with two windows: sizes stay
  apart, `activityLayout` goes to both.
- `MainScreen` gives `NAppShell` all of its places as `Workspace.svelte` does: look, tint, both bars, the panel of each
  side, the bottom. A panel is chosen in one function, `PanelContent`. Only Changes exists. The others open as an empty
  panel with their title and Hide button and nothing else: no words such as "coming soon". Say in `missing` which part
  fills each. The Log and the terminal have nothing to open yet: their icons show and are disabled, if the library can;
  if it cannot, a click does nothing, and the results file says so.
- **A gap the plan did not have, G31:** `NActivityBar` cannot move its icons: no `movable`, no `onmove`, no menu of a
  right click, which the web's `ActivityBar` has (`activityDrag.svelte.ts`). Add it to `library-gaps.md` and close it
  here: dragging inside a bar and to the other one with the line that shows the place, and `onContextMenu`. The rules of
  the drag are pure: port them with their tests. The menu goes through `WindowChrome.openContextMenu`.
- G09, G11 and G30 as the list says. G30: `wrap` in `NStack` as the web's `Stack` has it, with a scenario; then the two
  buttons of an empty Changes panel are whole in a narrow panel (`no-repository` in a small window shows it).
- Header: Back and Forward (disabled until part 27), the two bar buttons with `NLayoutIcon`, the theme button, Settings
  (disabled until part 52), the busy words, in the places and with the tooltips of `Header.svelte`, keys from
  `KeyText`. The branch button opens nothing until part 30, but gets its chevron and its counts of commits to push and
  pull, so that the header has the current app's width from now on.
- Commands that begin to work here: the bars, the panels that exist, the sidebar. Take them out of `CommandId.waiting`,
  and fill `shownPanels`, `isLeftSideOpen` and what else of `menuInputs` is real now.
- The panel's title gets Hide, as in the web. The mark of an open panel in the bar follows at once.
- The smallest window with both panels at their widest: the editor keeps its smallest width, the panels give way in the
  web's order (`shellLayout.ts`, which `NAppShell` follows). The saved sizes stay as they were.
- Scenes `shell-flat`, `shell-rounded`, `shell-narrow`, and one with the icons moved to other places. From now on the
  other scenes start with the bars shown on both sides, as the current app does: take the lines that closed them out of
  the settings of the web side.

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
