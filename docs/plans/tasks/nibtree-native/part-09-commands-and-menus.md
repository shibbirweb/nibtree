# Part 9: Commands, shortcuts and the menu bar

## Goal

The whole menu bar with the current app's items, keys and states. An item whose feature comes later is shown disabled
and is switched on by its part.

Features finished here: `menus`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-08.md`.
- `library-gaps.md`: G06.
- What it must do, in `docs/wiki/`: `usage/Menus.md`, `developer/How-the-Menus-Work.md`.
- `src/lib/menu/menuSpec.ts`, `menuState.ts`, `menuIds.ts`.
- `src/lib/commands/registry.ts`, `keybinding.ts`, `shortcutSettings.ts`.
- `src/lib/views/workspaceShortcuts.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `menuSpec.ts` is plain data, so the menu is ported as data and drawn by `NSMenu`.
- On macOS the web view sees a key before the menu does; in AppKit the menu comes first, so a key the editor owns must
  be left out of the menu's reach while the editor has the keyboard.
- Option changes the typed character: match by key code.
- Components it is made of: `NMenu`, `NDialog`, `NKbd`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the menu data, its states and the command registry with custom keys.
3. Build `NSMenu` from it, with Open Recent, the Window and Help menus.
4. Build the Shortcuts window and the shared context menu host (G06).
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `MenuSpecTests`, `MenuStateTests`, `KeybindingTests`, `RegistryTests`, `ShortcutSettingsTests`: the cases of
  the web tests.
- Tests: App test: every menu item has an action or is on the list of items waiting for a part.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A custom key that another
  command has; Keys on a layout that is not US; Menu keys while a dialog is open; Two windows with different states.
- Every job named under Known facts passes on the PR's last commit.
- G06: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Walk every menu; press the main shortcuts.
- Do not tick README Status: the advisor does after the merge.
