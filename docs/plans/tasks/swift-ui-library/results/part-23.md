# Part 23 results: WindowLayer

- Done: `NWindowLayer`, the Swift twin of the web `WindowLayer`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props as the web: `label` and the content. Also its story, 5 parity scenarios,
  `WindowLayerTests` (4 tests), the harness case and a web adapter, which puts the fixed layer in the scenario's
  frame (`contain: layout`, as for ToastHost).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - It is a stack layout with no gap over one canvas in the panel color. It takes exactly the room on offer, so
    content too tall for it goes off the bottom, as on the web. The caller puts it in an overlay of the window's
    content.
  - `GMWindowLayerTokens.layer` (the web's `z-index`) is not used: in SwiftUI the order of the overlays decides, and
    the toasts' overlay goes above the layer's.
  - The web's `returnFocus` is `NWindowLayerFocus`: it remembers the key window's first responder (for a text field,
    the field and not its shared editor) and makes it first responder again one turn after the layer went.
  - A click on the layer's own background gives it the keyboard, as `tabindex="-1"` does on the web. It also keeps
    the click from the window's content below.
  - Escape is the content's: `.onExitCommand` on the layer, as the story does.
- Files:
  - In `ui/swift`: `Sources/NibtreeUI/Components/NWindowLayer.swift`, `Sources/NibtreeUI/Layout/NWindowLayerLook.swift`,
    `parity/WindowLayer.json`, `Tests/NibtreeUITests/WindowLayerTests.swift` (new);
    `Sources/NibtreeShowcase/StoriesOverlays.swift`, `Sources/NibtreeShowcase/Parity/Groups/OverlaysNode.swift`
    (changed).
  - `ui/web/src/native/adapters/WindowLayer.svelte` (new).
- Open questions:
  - An `NInput` being typed in takes its text field away when it loses the keyboard, so a layer opened from there has
    no field to give it back to. AppKit fields that stay, and views SwiftUI focuses itself, should work.
  - The tests cover the remembering and giving back, not a layer opening and closing: that needs the key window.
  - No scenario has a file name too long for the toolbar: the web shortens it there, `NToolbar` does not yet.
- For part 58, look first at:
  - The web pictures of `window-layer-*`: the layer must fill the frame, as `toast-host-*` must.
  - Speed of `window-layer-empty` and `window-layer-bar-only`, where the web draws almost nothing.
  - By hand in the story: click a branch, open the layer, close it with Escape and with the button, then press an
    arrow key: the list must have the keyboard again. While the layer is open, clicks, scrolling and hover must not
    reach the list below.
- CI: see the pull request; only the two frontend jobs run.
- PR: #235 (draft, into `feat/GM-146-swift-ui-library`).
