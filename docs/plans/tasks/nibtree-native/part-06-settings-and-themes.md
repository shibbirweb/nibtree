# Part 6: Settings store and color themes

## Goal

The same settings as the current app, read from and written to `~/.nibtree-native`, checked value by value, with
themes, fonts and sizes applied at once. The Settings dialog itself is parts 52 and 53.

Features begun or continued, not finished: `color-themes` (until part 53).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-05.md`.
- What it must do, in `docs/wiki/`: `usage/Color-Themes.md`, `developer/How-Color-Themes-Work.md`.
- `src/lib/stores/settingsData.ts` (1364 lines).
- `src/lib/stores/settings.svelte.ts`.
- `src/lib/stores/configPatch.ts`.
- `src/lib/themes/apply.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- A `settings.json` that does not parse is never overwritten (`src-tauri/src/config.rs`).
- The 42 themes are already in `NibtreeTokens`; `.nibtreeTheme(light:dark:)` picks one by appearance.
- Commands it uses: `load_config`, `save_config`, `update_config`, `config_dir`, `os_info`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

Read 2026-12-25 at part 5's end. Names are fixed; what is inside may change when the compiler says so.

- One `SettingsStore` for each window, as in the current app, though all windows share one process: the core already
  sends `config-changed` to every window but the one that wrote, and each window keeps the layout keys of its own
  (`WINDOW_STATE_KEYS`). `MainWindow` owns it, beside `store` and `changes`.
- `native/Kit/Sources/NibtreeKit/Settings/`, pure and tested on Linux, no file over 300 lines:
  `Preferences.swift` with its sections in `Preferences+Editor.swift`, `+Terminal`, `+Git`, `+Files`, `+Tools`;
  `WindowState.swift` (the web's `UiState`), `SettingValues.swift` (the `pick...` checks), `FontFamilies.swift`,
  `ConfigPatch+Diff.swift` (`diff`, `applied`, `without`, `rebased`; the type is there since part 3),
  `SessionSteps.swift`. `Stores/SettingsStore.swift` loads, saves 200 ms after the last change and listens.
- Reading makes a value of every key and keeps unknown keys, so writing gives them back. Numbers are doubles: a whole
  one must be written as `13`, not `13.0`.
- What later parts own (`keybindings`, `aiAgentCommands`, `commitTemplates`, `openTabs`, `commitMessages`,
  `recentFileLists`, `activityLayout`) stays `JSONValue` here, written back as it was read, with a note of the part
  that will check it. Do not port the command list or the tab sessions for this.
- One file keeps both apps equal: `native/Kit/Tests/NibtreeKitTests/Fixtures/settings-cases.json`, with the defaults,
  the allowed words and ranges, and pairs of what a file holds and what is read from it (wrong types, out of range,
  old names, unknown keys). A Vitest test in `src/lib/stores/` makes it from `settingsData.ts` and fails when it is
  old; the kit test reads the same file. Add a key to the current app and both notice.
- Theme: `theme` sets `window.appearance` (nil follows macOS), which also gives the menus and sheets their look; the
  two theme ids go to `.nibtreeTheme(light:dark:)`. An id that is unknown or of the other mode gives the default of
  the mode (`pickThemeId`). A picture window keeps the appearance its scene gives it.
- Read the settings before the window shows, so no window opens in the wrong color first. If the core fails or takes
  over a second, show it with the defaults.
- There is no interface scale in the current app, whatever the steps above say: `uiFontSize` sets `--ui-size`. Look up
  what really follows it in `ui/web` (the document's font size and Markdown; most components have sizes of their own)
  and do the same, no more. Write in the results file what changes in the current app between 11 and 16.
- Code font: `NTypography.monoFamily` is fixed at start. Make it what the setting says, the first installed family of
  the list, and empty the font and text size caches that depend on it (`NTypography`, `NTextMetrics`). Every component
  redraws when `nibtreePalette` changes, so carrying the font there is the simple way to redraw all; the default must
  draw exactly as today, and cost nothing for each draw. Size, line height, weight and ligatures of code are kept in the
  store until the editor parts use them.
- A file that does not parse: the banner of part 4 with the current app's words ("settings.json could not be read", "It
  is left as it is. Open Settings to try again or reset it."), and nothing is written to that file. Notifications come
  in part 12, Settings in part 52.
- The current app does not watch its files: an edit by hand shows after a restart. Keep it so, and say it under By
  hand.
- Scenes get `settings` (an object put into `settings.json` on both sides). Add `theme-other`: another light theme and a
  high contrast dark one, on the messy demo.
- Lines at the edges of a widget, a hover and a selected row must be looked at in that high contrast theme.

- First, a small commit of its own: `develop` came in after part 5, and with it the web's `FileRow` shows its buttons
  also on the selected row and while something in the row has the focus. `NFileRow` shows them only under the pointer.
  Make it the same, with a test, and add a selected row with buttons to the `FileRow` scenario, as none has one.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the settings and state types with their defaults and limits, in files by section.
3. Port the patch: only what changed is sent, and `config-changed` from another window is applied.
4. Apply themes, interface scale and code fonts to every window.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SettingsDataTests`, `ConfigPatchTests`, `ThemeTests`: the cases of `settingsData.test.ts`,
  `configPatch.test.ts` and `apply.test.ts`.
- Tests: A check that every key and default equals the current app's: the test reads a JSON file that a Vitest test
  keeps equal to `settingsData.ts`.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A broken file, an empty file,
  unknown keys, values of the wrong type; Two windows changing different settings at once; A theme name that does not
  exist.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Edit `~/.nibtree-native/settings.json` while the app runs.
- Do not tick README Status: the advisor does after the merge.
