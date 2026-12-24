# Part 43 results: MediaView

- Done: `NMediaView`, the Swift twin of the web `MediaView`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props and defaults as the web: `kind`, `src`, `name`, `info`, `message`, `zoom` (a binding; the
  view keeps its own without one) and `actions`. Also its story, 11 parity scenarios, `MediaViewTests` (6 tests), the
  harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The fitting zoom is worked out from the view's room, so the first frame is right: `ImageRenderer` draws only one.
    The bar counts as one line high until the canvas has told its box (`barHeight`).
  - `NCanvasImage` is read at once, so an image that cannot be read shows its message in the first frame, and a new
    `src` shows again. On the web the message stays until the view is made anew.
  - Under a `message` the zoom controls are off, also after an image was shown; the web keeps them on then.
  - A PDF is PDFKit's `PDFView`, made only for the `pdf` kind without a message; its document goes with the view.
  - `NFlowLines` breaks the bar's items onto lines. `NToolbar`'s conflict bar keeps its own copy of that rule.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NMediaView.swift`, `Layout/NMediaViewLook.swift`,
    `Layout/NMediaPdf.swift`, `Logic/NFlowLines.swift` (new); `Logic/NZoom.swift` (`mediaInfo` added).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesMediaView.swift` and `Parity/Groups/EditorMediaView.swift` (new);
    `StoriesNavigation.swift`, `StoriesImageCanvas.swift` (its picture is shared) and
    `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/MediaView.json`, `ui/swift/Tests/NibtreeUITests/MediaViewTests.swift` and
    `ui/web/src/native/adapters/MediaView.svelte` (new).
- Open questions and differences from the web that no scenario shows:
  - A PDF itself: `ImageRenderer` cannot draw an AppKit view, so the `pdf` scenario shows a message. PDFKit's viewer
    also has no toolbar of its own, and a PDF that cannot be read leaves the area empty.
  - An empty `name` on a card takes a line in Swift and none on the web.
- For part 58, look first at:
  - `media-view-image-narrow`: where the bar wraps, and the info's wrapped words.
  - `media-view-image-fitted`: the zoom (75%) in the first frame, on both sides.
  - Speed: an image's view has a `GeometryReader`, the one part here that finished twins avoid.
  - By hand in the story: Cmd + wheel, Fit and 100%, and a real PDF, which the story does not have.
- For part 44 (MediaCompare): `NFlowLines` and `NZoom.mediaInfo` are ready to use.
- CI: see the pull request; only the two frontend jobs run.
- PR: #256 (draft, into `feat/GM-146-swift-ui-library`).
