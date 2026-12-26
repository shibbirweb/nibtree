# Part 53: Settings: Git, Terminal, Keyboard Shortcuts, Files and the rest

## Goal

The other sections, except what GitHub, AI, Automation and Updates add in their own parts.

Features finished here: `settings`, `settings-search`, `color-themes`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-52.md`.
- What it must do, in `docs/wiki/`: `usage/Settings.md`, `developer/How-Settings-Work.md`, `usage/Settings-Search.md`,
  `developer/How-Settings-Search-Works.md`, `usage/Color-Themes.md`, `developer/How-Color-Themes-Work.md`.
- `src/lib/views/settings/GitSettings.svelte`, `GitIdentitySettings.svelte`, `CommitTemplateSettings.svelte`,
  `TerminalSettings.svelte`, `TerminalBehaviorSettings.svelte`, `KeyboardShortcuts.svelte`, `FilesSettings.svelte`,
  `AboutSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NShortcutRecorder`, `NReorderList`, `NTable`, `NField`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Build Git, Terminal, Settings Files and About.
3. Build Keyboard Shortcuts with clashes shown.
4. Show a settings file that does not parse, as the current app does. Add the scene `settings-keyboard`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: Recording a key, a clash and Reset, on the models of part 9; the broken settings file is never written.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A shortcut that macOS owns; A
  template of 50 lines; The file is fixed by hand while the dialog is open.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Change a shortcut and use it.
- Do not tick README Status: the advisor does after the merge.
