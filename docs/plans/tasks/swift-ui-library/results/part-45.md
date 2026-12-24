# Part 45 results: ElementHost

- Done: `NElementHost`, the Swift twin of the web `ElementHost`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `label`, `fill`, `surface`, `hidden`, `clip`, `stretch`,
  `onready` and the content. Also its story (one AppKit field that moves between two hosts), 10 parity scenarios,
  `ElementHostTests` (10 tests) and the harness case. No web adapter: JSON holds every prop but `onready`.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The element is an `NSView` as big as the box, behind the content. It is made only with an `onready`, so a host
    with content alone has no AppKit view.
  - `onready` is told on a later turn of the main queue, once the element is in a window, and the cleanup runs on a
    later turn too: both change the app's state, which a view update must not do. A new `onready` closure does not
    run again; on the web a changed function does.
  - `hidden` keeps the element, the mounted views and the content's state. A parked view keeps its size.
  - `NElementHostLayout` measures the content only when its height counts: not for `cover` or `stretch`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NElementHost.swift`, `Layout/NElementHostLook.swift` and
    `Layout/NElementView.swift` (new).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesElementHost.swift`, `Parity/Groups/LayoutElementHost.swift` and
    `Parity/Groups/LayoutSplitProps.swift` (new; the last holds structs moved out of `LayoutNode.swift`, which was
    near 300 lines); `StoriesLayout.swift` and `Parity/Groups/LayoutNode.swift` (changed).
  - `ui/swift/parity/ElementHost.json`, `ui/swift/parity/ElementHost.fills.json` and
    `ui/swift/Tests/NibtreeUITests/ElementHostTests.swift` (new).
- Open questions and differences from the web that no scenario shows:
  - A stack with a gap still keeps one for a hidden host; the web's `display: none` keeps none. A fix belongs in
    `NStackLayout`, which every stack uses, so it is left out here.
  - `cover` fills the `NElementHost` it sits in. In a plain stack it does not reach a positioned parent further up.
  - In a row, a host without a `fill` is as high as its content, like `NStack`; the web stretches it.
  - Mounted views lie behind the content, and not below it as in the page's flow.
- For part 58, look first at:
  - `element-host-grow` and `element-host-grow-row`: the share of the free length.
  - `element-host-hidden`: the hidden hosts take no room.
  - `ElementHostElementTests`: when the element is told, and its size in a hosting view.
  - By hand in the story: the field keeps its text when it moves, and the emptied slot gets lower.
- CI: see the pull request; only the two frontend jobs run.
- PR: #258 (draft, into `feat/GM-146-swift-ui-library`).
