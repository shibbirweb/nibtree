# Part 44 results: MediaCompare

- Done: `NMediaCompare`, the Swift twin of the web `MediaCompare`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `sides` (a pair of `NCompareSide`), `zoom` (a binding; the
  view keeps its own without one) and `onError`. Also its story, 9 parity scenarios, `MediaCompareTests` (7 tests),
  the harness case and a web adapter. The web's `syncedScroll` is now `NZoom.syncedScroll`.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the bar's band, the heads with their words, the line between the sides and the messages. Only the
    zoom controls, images and PDFs are views of their own.
  - The fitting zoom is worked out from the view's room, so the first frame is right. Only a compare of two images
    has a `GeometryReader`; the bar does not wrap, so its height comes from the tokens.
  - The echo of a synced scroll is dropped on the next turn of the main queue (`NCompareScroll`), after the other
    canvas has told its scroll; the web waits for an animation frame.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NMediaCompare.swift`, `Layout/NMediaCompareLook.swift` and
    `Layout/NMediaCompareFace.swift` (new); `Logic/NZoom.swift` (changed).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMediaCompare.swift` and
    `Parity/Groups/EditorMediaCompare.swift` (new); `StoriesNavigation.swift` and
    `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/MediaCompare.json`, `ui/swift/Tests/NibtreeUITests/MediaCompareTests.swift` and
    `ui/web/src/native/adapters/MediaCompare.svelte` (new).
- Open questions:
  - Likely a web bug, copied here: with an image on one side only (added or deleted), Fit means 100%, since the side
    without an image counts as a box of no size. A large added image is not fitted. A fix belongs in both twins
    (`MediaCompare.svelte`'s `fitted`, `NMediaCompareLook.fitsBoth`), as its own change.
- Differences from the web that no scenario shows:
  - When an image side turns into a message, the web still fits the other image by the box it measured before; Swift
    shows it at 100%, as on a fresh web view.
  - A PDF itself, an image that does not fit and an image that could not load: see parts 42 and 43.
  - The heads' words and the messages cannot be selected as text, since the canvas draws them.
- For part 58, look first at:
  - `media-compare-fitted`: the shared zoom in the first frame, on both sides.
  - `media-compare-long-text`: where the label is cut, and the message's wrapped, centered lines.
  - `media-compare-images`: the info's digits and the line between the sides.
  - By hand in the story: scroll one zoomed image and see the other follow without a jump back; the missing image's
    message; the whole name in a tooltip on a head.
- CI: see the pull request; only the two frontend jobs run.
- PR: #257 (draft, into `feat/GM-146-swift-ui-library`).
