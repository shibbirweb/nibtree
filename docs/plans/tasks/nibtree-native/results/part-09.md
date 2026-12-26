# Part 9 results: commands, shortcuts and the menu bar

## Check list

"Rule" is a kit test (job K, on Linux). "Same file" means that both apps read one file of cases, the current app in a
Vitest test (job F) and this one in a kit test. "Window" is a test in job A and "library" one in job L: both run on
macOS only, and this part did not wait for them, so nothing in `native/App` or `ui/swift` was compiled yet.

- [x] The menu bar's items, words, order, keys, check marks and submenus, for the app and the merge tool: same file.
- [x] What is on, checked, hidden and renamed, in 28 kinds of windows, every item seen on and off: same file.
- [x] Every command with its usual keys, and the Shortcuts window's rows, also with custom keys: same file.
- [x] An item that waits for its part is on the list `CommandId.waiting`, with the part's number: rule.
- [ ] The real `NSMenu` has the items of the data, each with something behind it: window.
- [x] Open Recent's lines, without what is open, and Clear Recent: rule. In the menu itself: window, not run yet.
- [x] The recent lines of the header's menu, and Open Recent in New Window: rule; the current app's picture: scenes.
- [x] Custom keys: read from the file, reserved and bare ones ignored, a removed one leaves none: same file, rule.
- [x] A custom key that another command has: the first in the menu bar that can run, an editor's before it: rule.
- [x] Keys on a layout that is not US: German and French as data, Dvorak by the typed letter: rule.
- [ ] The layout of the machine is read, and the menu follows a change of it: window for the first, by hand the second.
- [x] Menu keys while a dialog is open: only typing and macOS's own: rule. In a real window: window, not run yet.
- [ ] Two windows with different states, and a check mark that follows the window in front: window.
- [x] A text field keeps Cmd+A, C, V, X, Z and the arrows with Cmd and Option: rule.
- [ ] A view that owns a key gets it, and one inside it too (`KeyOwning`): window, with a view made for the test.
- [x] The Shortcuts window's filter, and nothing found: rule. Its look: scenes `shortcuts` and `shortcuts-small`, the
  current app's side; the native side is job A.
- [ ] A menu opened by a right click in a window behind (G06): library.
- [ ] Whether AppKit offers keys without Cmd (Ctrl+\`, Option+Z, F7) to the menu before the view: by hand, once one of
  those commands works (parts 22, 40, 49).

## Done

- `native/Kit/Sources/NibtreeKit/Menus/`: `CommandId` (190 commands), `MenuSpec`, `MenuInputs`, `MenuState`,
  `CommandRegistry` with `CommandView` and its reasons, `Keybinding` with `PressedKey`, `KeyText`, `KeyboardLayout` with
  `MenuKey`, `CustomKeys` with `ShortcutSettings` and `ShortcutRow` (for part 53), `ShortcutHelp`, `KeyRouter`.
- `Preferences.keybindings` is checked now, and no key of `later` in `settings-cases.json` any more.
- `native/App`: `MenuBar` (one for the app), `KeyedMenu`, `CommandRunner` (one for each window), `ShortcutsWindow`,
  `WindowContextMenu` with `WindowChrome.openContextMenu` (the shared host for parts 14, 16 and 28).
- `ui/swift`: `NMenu` finds the window it is in, listens to that one and brings the keyboard to it.

**For a part that brings a command:** take its line out of `CommandId.waiting`, give `CommandRunner` its action, add
it to `working` in `WaitingCommandsTests`, and fill its fields of `MainWindow.menuInputs`. An editor or terminal takes
`KeyOwning`. A label with keys uses `KeyText.words(command.keys(...))`.

## Changed from the part's Code section

- The common file is five, as one would be longer than 300 lines: `menu-cases`, `command-cases`, `shortcut-cases`,
  `menu-state-cases` and `menu-git-cases`. When the current app changes, `src/lib/menu/nativeCases.test.ts` fails in CI
  and prints the file as it has to be.
- `KeyPress` is called `PressedKey`: SwiftUI has a type of that name.
- `ownsKey` is a function of the protocol `KeyOwning`.

## Differences from the current app

- While a dialog is open the items it stops are grey; there, they look usable and do nothing.
- Cmd+W closes the window until part 16. Close Tab itself is grey.
- Clear Cache is not in the menu: there is no web view whose memory it could give back.
- An item's key is shown as the layout types it (⌘ß for ⌘- on a German keyboard); the place of the key is the same.
- A state that changes while a menu is open shows when it opens the next time.
- Change Shortcuts in the Shortcuts window is grey until part 53.
- The app's name in the Shortcuts window's first group and in Help is "Nibtree Native".

## Put right in part 10

- `WindowChrome` named a type `WindowContextMenu` that was declared as `ContextMenu`, so the app could not compile. Found
  by reading, as job A never ran for this part.

## Left

- Recent folders on the welcome screen (part 13). Which remotes are on GitHub or have a page (parts 30, 60).
- G06 is closed in the code; its test runs on macOS. Popovers and dialogs still take the window with the keyboard, as
  only a click or a command in that window opens one.

## Decisions

- One route for keys (`KeyRouter`): the view that owns a key, a text field's editing keys, a command that can run,
  then macOS's own items. Of several commands with a key, one that cannot run does not stop the next one.

## Files

`native/Kit/Sources/NibtreeKit/{Menus,Rules,Settings}/`, `native/App/Sources/NibtreeScreens/`, `native/scenes/`,
`native/scripts/pictures/`, `src/lib/menu/nativeCases.test.ts` and `nativeCaseInputs.ts` (tests only),
`ui/swift/Sources/NibtreeUI/{Components/NMenu,Layout/NMenuWatch,Layout/NMenuWindow}.swift`.

## By hand

- **Cmd+O no longer opens a folder.** It is Go to Class as in the current app, and grey until part 26. Open a folder
  with File > Open Folder... or from the header.
- Walk every menu: File, Edit, View, Code, Git, Window, Help. Grey is right for most items now.
- Press Cmd+Shift+N, Cmd+=, Cmd+-, Cmd+0, Cmd+Shift+W, Cmd+W, Cmd+M, Cmd+H, Ctrl+Cmd+F.
- View > Appearance > Dark in one window: the check mark is there in the other one too.
- Help > Keyboard Shortcuts: type "terminal", clear it, press Escape. In its field try Cmd+A, Cmd+C, Cmd+V and Cmd+Z.
- Write `"keybindings": {"view.themeDark": "Cmd+Shift+Y"}` into `~/.nibtree-native/settings.json` while the app is
  closed, start it and press the key.
- Switch the keyboard to German and open the View menu.

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51840382412 | first push, draft | F, W | failed as planned: it printed the five common files |
| 51840928561 | `8498b088` | K, S | K passed: 237 tests; S failed: the step `openShortcuts` did not find the item |
| 51841981518 | `60231e85` | K, S | passed; the pictures `shortcuts` and `shortcuts-small` looked at, light and dark |
| 51841981601 | `60231e85` | F, W | passed |
| 51843233794 | last commit | L | passed on macOS, G06's test too |
| 51843233794 | last commit | A | cancelled before it ran; part 10's job A is the first to compile this part's app code |

The other runs of the last commit are on pull request 282.

Later (2026-12-26): its app code compiled and passed its tests on macOS with part 10's run 51846771759. Nothing had to
be fixed.
