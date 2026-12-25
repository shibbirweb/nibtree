# Part 42 results: ImageCanvas

- Done: `NImageCanvas`, the Swift twin of the web `ImageCanvas`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `src`, `alt`, `scale`, `onMeasure`, `onZoom`, `onScroll`
  and `onError`; the web's `element` is an `NImageCanvasControl` passed to `.control(_:)`. Also its story, 9 parity
  scenarios, `ImageCanvasTests` (10 tests), the harness case and a web adapter.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - `src` is a `data:` or a `file:` URL, read at once on the main thread; any other URL counts as a failed image.
    Canvases of one URL share the image, which is freed with the last of them (the web's `releaseMedia`).
  - At rest one canvas draws the checkerboard and the image. An AppKit scroll view takes over the image once it does
    not fit, or once the pointer enters a canvas with `onZoom`, since SwiftUI on macOS 14 cannot hear a wheel.
  - `onZoom` gets `true` for in and `false` for out, as `NZoom.next(_:up:)` takes it. A wheel turn asks for a step per
    event, as on the web; a pinch asks for one per quarter (`NPinchSteps`).
  - The image's `src` is a list of pieces in the scenarios, which the adapter and the harness join.
  - The web harness page (`NativePage.svelte`) now also waits for its images before it is marked ready, or a picture
    could be taken before the image is sized.
- Files:
  - In `ui/swift/Sources/NibtreeUI` (new): `Components/NImageCanvas.swift`, `Layout/NImageCanvasLook.swift`,
    `Layout/NImageCanvasHost.swift`, `Logic/NCanvasImage.swift`, `Logic/NPinchSteps.swift`.
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesImageCanvas.swift` and `Parity/Groups/EditorImageCanvas.swift`
    (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift` (changed).
  - `ui/swift/parity/ImageCanvas.json`, `ui/swift/Tests/NibtreeUITests/ImageCanvasTests.swift` and
    `ui/web/src/native/adapters/ImageCanvas.svelte` (new); `ui/web/src/native/NativePage.svelte` (changed).
- Open questions and differences from the web that no scenario shows:
  - An image that does not fit: `ImageRenderer` cannot draw a scroll view, and the web's scroll bars take room.
  - An image that could not load: the web shows WebKit's broken image and `alt`; Swift shows only the checkerboard.
  - An animated image shows its first frame.
- For part 58, look first at:
  - `image-canvas-zoomed-in` and `image-canvas-fitted`: how each side smooths a scaled image's edges.
  - `image-canvas-svg`: AppKit draws the SVG into the canvas's context.
  - The checkerboard's edges: WebKit paints them with a conic gradient, Swift with squares.
  - By hand in the story: Cmd + wheel and pinch, scroll a zoomed image, and the missing image's message.
- For part 44 (MediaCompare): `NImageCanvasControl` gives `seen`, `page` and `scroll(to:)`; the web's `syncedScroll`
  is not ported yet.
- CI: see the pull request; only the two frontend jobs run.
- PR: #255 (draft, into `feat/GM-146-swift-ui-library`).
