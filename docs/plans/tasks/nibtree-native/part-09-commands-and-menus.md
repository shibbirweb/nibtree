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

Read 2026-12-26 at part 8's end. Names are fixed; what is inside may change when the compiler says so.

- **First:** read the macOS runs part 8 left (its PR 281: jobs A, L, P; and run 51835137679, the loop on the test that
  waited without an end). Write what they say into `results/part-08.md`. If the loop hung in another test than the one
  that was fixed, find that one before anything else.
- `native/Kit/Sources/NibtreeKit/Commands/` holds the core's commands already, so the app's own go to a new folder
  `Menus/`: `CommandId.swift` (an enum with the words of `menuIds.ts` and `APP_COMMAND_IDS`), `MenuSpec.swift` with
  `+File`, `+Edit`, `+View`, `+Git` and so on as `menuSpec.ts` for macOS, `MenuInputs.swift`, `MenuState.swift` with
  `+Git`, `CommandRegistry.swift`, `Keybinding.swift`, `ShortcutSettings.swift`. Pure, no file over 300 lines. The
  palette's list (`paletteList`, `fuzzy.ts`) is part 25: leave it.
- One file keeps both apps equal, as for the settings in part 6: `Fixtures/menu-cases.json`, made and checked by a
  Vitest test, with the whole macOS menu (ids, words, keys, check marks, order, submenus, `visibleWith`), the registry,
  and pairs of inputs and states, enough that every id is seen both enabled and disabled. The kit test reads the same
  file. The app's name is the one word that differs: "Nibtree Native".
- What an item does: `CommandRunner` in `NibtreeScreens`, one dictionary from id to a closure for a window. Items
  without one are disabled whatever the state says, and `waitingCommands` (id to the part that brings it) must name each
  of them, or the test fails. Later parts take their line out. Do not write "coming soon" anywhere.
- `keybindings` was kept unchecked in part 6: `Preferences.keybindings` now reads it by `pickKeybindings`. Take it off
  the `later` list of `settings-cases.json`.
- `NSMenu`: one menu bar for the app, built once. `MenuBar` (an `NSMenuDelegate` and `NSMenuItemValidation`) asks the
  window in front for its `MenuInputs` when a menu opens or a key equivalent is looked up: no copy to keep in
  step and no timer. Items that come and go use `isHidden`. No window (the last one closes the app, but one may be in
  the Dock): only what needs none.
- **Keys.** AppKit asks the menu before the view, the web the other way around. For now: a text field keeps its own
  editing keys (Cmd+A, C, V, X, Z and the arrows with Cmd and Option), and a sheet or dialog keeps the menu from running
  anything but them and Quit. Editors and the terminal add their keys in parts 21 and 49 through one function,
  `ownsKey`, of the view that has the keyboard: build that door now, test it with a fake view.
- Match by key code as `keybinding.ts` does. `keyEquivalent` is a character of the present layout: get it from the key
  code with `UCKeyTranslate`, and again when the layout changes (`NSTextInputContext` tells). Test with a German and a
  French layout as data. F keys, arrows, Delete and Return have their own characters.
- Cmd+W closes the window until part 16, Cmd+O is Go to Class as in the current app from now on: tell it in the results
  file under By hand, as the owner used Cmd+O for Open Folder in the first builds.
- System items (`Services`, `Hide`, `Minimize`, `Zoom`, `Enter Full Screen`, `Bring All to Front`) use AppKit's
  selectors, `servicesMenu`, `windowsMenu` and `helpMenu`. The three theme items and the zoom items work through the
  `SettingsStore`: they are the first to prove a check mark that follows a setting in two windows.
- Open Recent: `recentEntries.ts` is part 13's; build the submenu from data and leave it to that part to fill, unless it
  is as small as it looks. Then also take the header's missing recent lines in.
- G06: `NMenu` opened by a right click in a window behind. The list says it listens to the wrong window; the menu's
  watcher must take the window of its own view. A test with two windows.
- The Shortcuts window: find it in the current app first (`src/lib/help/`), and use its groups and words.
- No scene can show the menu bar. The fixture is the proof, with an app test that walks the real `NSMenu` and compares
  it with the kit's data: order, words, keys, targets.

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
