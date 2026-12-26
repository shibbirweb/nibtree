# Part 4: A window that opens a real repository

## Goal

File > Open Folder shows a real folder: its repositories, the branch and the changed files, read only, and it follows
changes on disk. This is the first app worth trying.

Features begun or continued, not finished: `workspaces` (until part 8).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-03.md`.
- `library-gaps.md`: G10.
- What it must do, in `docs/wiki/`: `usage/Workspaces.md`, `developer/How-Workspaces-Work.md`.
- `src/lib/views/Workspace.svelte`.
- `src/lib/views/Header.svelte`.
- `src/lib/views/ChangesView.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NListRegion` and the other list twins were never seen in a window: their pictures come from `ImageRenderer`, which
  cannot draw a scroll view.
- The window is 1400 x 880, at least 960 x 600, with the window buttons at 14, 23.5 (`src-tauri/tauri.conf.json`).
- Components it is made of: `NAppShell`, `NAppHeader`, `NActivityBar`, `NListRegion`, `NFileRow`, `NSectionTitle`,
  `NEmptyState`, `NStatusBar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready; after the merge, everything
  (milestone 1).

## Code

Read 2026-12-25 at part 3's end. Names are fixed; what is inside may change when the compiler says so.
- Only the shape of what later parts grow: settings, menus, tabs, pickers and actions stay out. Part 8 does workspaces
  in full, part 9 menus, part 10 the bars and panel sizes, part 28 the Changes list.
- `native/Kit/Sources/NibtreeKit/Stores/WorkspaceStore.swift`: `@MainActor @Observable public final class`, made with
  a `CoreClient` and a window label. Holds the folders, repositories, `statuses` by repository root, refs of the
  active one, the active repository, and an error to show. Split by area into files under 300 lines.
- Methods: `open(folderPath:)`, `setActiveRepository(root:)`, `refresh()`, `close()`. The error of a folder that is
  gone or cannot be read is kept for the screen, never dropped.
- Statuses: `get_status` with the known hash; at most a few repositories at once. An answer for a folder or repository
  no longer open is dropped, and an older answer never replaces a newer one.
- Events: one task over `client.events(for:)`, begun **before** the first read, so no change between is missed.
  `repo-changed` reads what it names, `workspace-changed` with `reposChanged` looks for repositories again. The rules
  are pure: port `src/lib/stores/refreshPlan.ts` with its tests; read `repo.svelte.ts` from line 420 for how it is
  used.
- Changes list: port `src/lib/views/changes/sections.ts`, `fileStatus.ts` with their tests as pure kit code
  (`Rules/`): the sections, groups, counts and order. Leave out what only commits need.
- `Observable` comes from `Observation`, which Linux has.
- `MainScreen(store:)`: `NAppShell` with `NAppHeader` (folder, repository and branch as text or plain buttons; the
  words as in `Header.svelte`: "HEAD detached at ...", "No branch"), one side panel with the Changes list
  (`NListRegion`, `NSectionTitle`, `NFileRow`), `NStatusBar`, and `NEmptyState` while nothing is open. A long list is
  lazy.
- `MainWindow` owns its store; closing it calls `releaseWindow`. `AppDelegate` starts the core, and calls `shutdown()`
  off the main thread when the app ends (`applicationShouldTerminate`, `.terminateLater`).
- File > Open Folder... with Cmd+O: `NSOpenPanel` as a sheet, folders only. A folder on the command line opens at
  start; arguments that begin with `-` are not folders.
- G10: the header moves the window and answers a double click as macOS is set to (`AppleActionOnDoubleClick`); the
  window buttons stand where the current app has them, also after a resize and full screen. What needs a hand goes to
  the owner's list.
- `--check <folder>`: opens it, waits for every status, prints the counts by repository and exits, so job A tries the
  packed app on the messy demo with a `HOME` of its own.
- Pictures: job A also draws the main window for the messy demo, light and dark, from a real window's content view
  (`cacheDisplay`), since `ImageRenderer` cannot draw a scroll view, and keeps them as an artifact. Look at each one
  if the run is there before the part ends; if not, the advisor does.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Write `WorkspaceStore` in the kit, small: folders, repositories, statuses, the active repository, and the refresh
   after `repo-changed` and `workspace-changed`.
3. Compose the window: header with repository and branch, the Changes list by repository, the status bar. A folder can
   also be given on the command line.
4. Try the header in a real window: moving it, its double click, the window buttons' place (G10).
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WorkspaceStoreTests` on the messy demo: the repositories in the right order, the nested one its own, counts
  equal to `git status`, a file written on disk shows up.
- Tests: App test: the window's content is made for the messy demo without a crash, light and dark.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No repository in the folder; A
  repository in a merge, with no commits, and with a detached HEAD; A folder removed while it is open; Long names in
  the header and the list.
- Every job named under Known facts passes on the PR's last commit.
- G10: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Part 5 brings the pictures; until then job A's test must make the window with the messy demo, light and dark.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 1.
- Do not tick README Status: the advisor does after the merge.
