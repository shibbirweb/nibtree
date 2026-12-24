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

To be written just before this part starts.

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
