# Part 52: Settings: the dialog, search, Appearance, Editor and Layout

## Goal

The Settings dialog with its search and the first sections, every change applied at once.

Features begun or continued, not finished: `settings` (until part 53), `settings-search` (until part 53),
`color-themes` (until part 53).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-51.md`.
- What it must do, in `docs/wiki/`: `usage/Settings.md`, `developer/How-Settings-Work.md`, `usage/Settings-Search.md`,
  `developer/How-Settings-Search-Works.md`, `usage/Color-Themes.md`, `developer/How-Color-Themes-Work.md`.
- `src/lib/views/SettingsDialog.svelte`, `src/lib/views/settings/settingsSearch.ts`, `settingsRows.ts`,
  `settingsVisibility.ts`, `AppearanceSettings.svelte`, `ColorThemePicker.svelte`, `Editor*.svelte`,
  `LayoutSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The dialog has 12 sections (`SettingsDialog.svelte:21`): Appearance, Editor, Git, Layout, Terminal, AI, Keyboard
  Shortcuts, GitHub, Automation, Updates, Settings Files, About.
- Components it is made of: `NDialog`, `NSideNav`, `NSettingRow`, `NSwitch`, `NSelect`, `NSlider`, `NFontSample`,
  `NThemeSwatch`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

**Left by others**: the message "Recent Files is off" (`WindowPopups.openRecentFiles`, part 25) has a button "Open
Settings" in the current app, which opens the page Editor.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the search index and which rows show.
3. Build the dialog, then Appearance, Editor and Layout. Clean stop point: after Appearance.
4. Add the scenes `settings-appearance` and `settings-editor`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add the MCP tool `open_settings` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and take it out of `later` in
   `ToolDefsTests`.

## Done when

- Tests: `SettingsSearchTests`, `SettingsVisibilityTests`, `FontFamilyTests` from the web tests.
- Tests: Every setting of the store has a row, or is on a short list with a reason.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Search with no result; A font
  that is not installed; Reset to Defaults; The dialog in the smallest window.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Try every theme picker and search for "wrap".
- Do not tick README Status: the advisor does after the merge.
