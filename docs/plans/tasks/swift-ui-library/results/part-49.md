# Part 49 results: RichEditorHost

- Done: `NRichEditorHost`, the Swift twin of the web `RichEditorHost`, written but **not compiled**: no Swift job runs
  before part 58 (D13). Same props and defaults as the web: `label`, `status`, `notice`, `variant`, `onready`,
  `onclick`, `onauxclick`, `onkeydown` and `onscroll`; the bindable `page` is `.control(NRichEditorHostControl)` with
  `top`, `scroll(to:)` and `focus()`. Also its story, 8 parity scenarios, `RichEditorHostTests` (10 tests), the harness
  case and a web adapter that mounts a scenario's `html`.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - Two ways to fill the page. `onready` gives an `NSView` for an AppKit editor, in the document's column and padding.
    `content` is a SwiftUI document with its own padding, such as an `NMarkdownView`; the web needs only `onready`.
  - A page with `onready` always has a scroll view, so an editor never moves. One with `content` gets it once it does
    not fit, and the content's state starts over then, as in the other twins.
  - The status, the notice and the background are one canvas at rest. The AppKit view that hears clicks, keys and
    scrolling is there only when the app listens, or for a `preview` that scrolls (its tab stop).
  - The handlers get the `NSEvent`; `onkeydown` returns true to keep the key, as in `NCommandPalette`. A click is a
    press let go within 3 points, so selecting text over a link is none.
  - `NElementView` now hears when a mounted view changes its own frame, so a page grows with its editor. This also
    fixes `NElementHost` without a `fill`.
- Files:
  - In `ui/swift/Sources/NibtreeUI`: `Components/NRichEditorHost.swift`, `Layout/NRichEditorHostLook.swift`,
    `Layout/NRichEditorHostLayout.swift` and `Layout/NRichEditorHostWatch.swift` (new); `Layout/NElementView.swift` and
    `Layout/NMarkdownPage.swift` (changed; `widest` and `padding` are no longer private).
  - In `ui/swift/Sources/NibtreeShowcase`: `StoriesRichEditorHost.swift` and
    `Parity/Groups/EditorRichEditorHost.swift` (new); `StoriesNavigation.swift` and `Parity/Groups/EditorNode.swift`
    (changed).
  - `ui/swift/parity/RichEditorHost.json`, `ui/swift/Tests/NibtreeUITests/RichEditorHostTests.swift` and
    `ui/web/src/native/adapters/RichEditorHost.svelte` (new).
- Open questions and differences from the web that no scenario shows:
  - No scenario has a page that scrolls: the web's scroll bar takes room beside the page, macOS's does not.
  - A click on an empty part of the page does not give the page the keyboard; on the web it does.
- For part 58, look first at:
  - `rich-editor-host-notice` and `rich-editor-host-wide`: the notice's border over its tint, and its place at 920.
  - `rich-editor-host-failed`: the joined margins between the status and the notice.
  - `RichEditorHostPageTests`: the element's column, its growth, and the scrolling through the control.
  - By hand in the story: type until the page scrolls, click in the text and in the preview, and press keys in both.
- For part 47: pass the document as `content` with `variant: .preview`; its links are `NMarkdownView`'s `onLink`.
- For part 48: build the text view in `onready`. The web's `.ProseMirror` is at least 60% of the window high, so a click
  under the text lands in it; the text view needs a `minSize` for that.
- CI: see the pull request; only the two frontend jobs run.
- PR: PRNUM (draft, into `feat/GM-146-swift-ui-library`).
