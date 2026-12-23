# Part 30 results: Dialog

- Done: `NDialog`, the Swift twin of the web `Dialog`, written but **not compiled**: no Swift job runs before part 58
  (D13). Same props, names, defaults and presets as the web, with `children` as `content` and the four snippets as
  closures that can be left out. Also ports of `dialogKeys`, `dialogMove`, `dialogLayout` and `dialogFocus`, its story,
  12 parity scenarios (three files), `DialogTests` (15 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - Put it in an overlay of the window's content: it fills that room. The web's `vh` and `vw` are shares of the room.
  - `onclose` returns a `Bool` (false keeps it open), as Swift has no "nothing or false".
  - Keys come from an event monitor, so they work wherever the keyboard is. `NOpenLayers` (new) keeps the order of the
    open dialogs, popovers and menus, so Escape closes only the one on top; the Popover, Menu and CrumbPopup watches
    now enter themselves there.
  - `urgent` keeps Command and Control shortcuts from the app, but not the ones that edit text or the system's own
    (quit, hide, minimize, next window).
  - It takes the keyboard from the view behind it and gives it back. When another dialog opens in its place, that one
    gives it back.
  - The body gets a scroll view only once it does not fit, and starts over at that moment.
  - `NPopupBox` takes another shadow now, for the lifted one while a dialog is moved.
- Files:
  - In `ui/swift/Sources/NibtreeUI`, new: `Components/NDialog.swift`; `NDialogLook.swift`, `NDialogLayout.swift`,
    `NDialogWatch.swift` and `NOpenLayers.swift` in `Layout/`; `NDialogKey.swift` and `NDialogMove.swift` in `Logic/`.
    Changed: `NPopupBox.swift`, `NPopoverWatch.swift`, `NMenuWatch.swift` and `NCrumbPopupWatch.swift` in `Layout/`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesDialog.swift` and `Parity/Groups/OverlaysDialog.swift` (new);
    `StoriesOverlays.swift` and `Parity/Groups/OverlaysNode.swift` (changed).
  - `ui/swift/parity/Dialog.json`, `Dialog.panel.json` and `Dialog.split.json`,
    `ui/swift/Tests/NibtreeUITests/DialogTests.swift`, `ui/web/src/native/adapters/Dialog.svelte` (new).
- Open questions:
  - A drag that starts on the close button of a `contentTitle` head moves the dialog too; the web's does not.
  - Focus on the first field counts on SwiftUI to pass it down from the box, as for `NPopover`. Not proven.
  - `NInput` at rest is not a text field yet, so Return in it starts editing instead of submitting.
  - A message's or panel's children stack in a column; the web lets bare texts there flow on one line.
  - No scenario shows a scrolling body: `ImageRenderer` cannot draw a scroll view.
- For part 58, look first at:
  - Whether the default closures of `NDialog.init` (`= { EmptyView() }` for a generic view) compile: no other twin
    has them. If not, add inits with `where Toolbar == EmptyView` and the like, as `NToolbar` does.
  - Every scenario is 800 points high, the web page's own height, since the web sizes a dialog by the page. The page
    is 1000 wide, so each frame must stay at least 32 points wider than its dialog.
  - The web adapter is `inert`, so no focus ring shows. Check that no ring is in the web pictures.
  - By hand in the story: Escape with a menu open over a dialog, the form's first field, Cmd+Return, moving the message
    and Settings by their titles, the panel's scrolling, and an arrow key in a list after a dialog closed.
- CI: see the pull request; only the two frontend jobs run.
- PR: PRNUM (draft, into `feat/GM-146-swift-ui-library`).
