# Part 10 results: PatchView

- Done: `NPatchView`, the Swift twin of the web `PatchView`, written but **not compiled**: no Swift job runs before
  part 58 (D13). One canvas draws the box, the tinted lines and the text at rest. It becomes selectable text once the
  pointer is over it, and a scroll view once the patch does not fit. Also its story, six parity scenarios,
  `PatchViewTests` (11 tests) and the harness case. A web adapter, `ui/web/src/native/adapters/PatchView.svelte`, lets
  a scenario give `patch` as a list of lines, as CodeView's does for `source`.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The shared `NStackLayout` changed. The web's `min-height: 0` lets a patch get less room than its text and scroll;
    the stack always gave a growing child its whole content. A child can now set `NStackShrinks`, and only
    `NPatchView` does. Stacks without such a child should lay out as before.
  - Tints are as wide as the box, or as their own line when that is wider, as on the web. So when a patch is scrolled
    sideways, the tint of a short line ends before a long line's does.
  - Past 200 lines the patch is drawn and selected 200 lines at a time, as in CodeView.
  - Tabs are drawn, and copied, as spaces, 8 to a stop as in CSS. The "\r" of Windows lines is not drawn or copied.
  - `NPatchLine` (kind and text) is public, for the `lines` prop.
- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NPatchView.swift`,
  `Sources/NibtreeUI/Layout/NPatchViewLook.swift` (rows, sizes, drawing),
  `Sources/NibtreeUI/Layout/NPatchViewLayout.swift` (layout, canvas, pages, selectable text),
  `Sources/NibtreeUI/Logic/NPatchLines.swift`, `Sources/NibtreeUI/Layout/NStackLayout.swift` and `NExactWidth.swift`
  (`NStackShrinks`), `Sources/NibtreeShowcase/Parity/Groups/EditorNode.swift`,
  `Sources/NibtreeShowcase/StoriesNavigation.swift`, `parity/PatchView.json`,
  `Tests/NibtreeUITests/PatchViewTests.swift`.
- Open questions:
  - No scenario shows a patch that scrolls: `ImageRenderer` cannot draw a scroll view. The tests cover when it scrolls.
  - One very long line (a minified file) makes a canvas as wide as that line, which may be more than a layer holds.
    CodeView has the same limit.
  - The patch is split again each time its parent's body runs. The app cuts patches at 200 KB; if that shows, share the
    lines as `NCodePage` does.
  - `NStack` with `grow` and `scroll` also keeps its whole content's height, so it may need `NStackShrinks` too.
- For part 58, look first at:
  - The existing stack scenarios and the toolbar speeds, since `NStackLayout` changed.
  - `patch-view-files`: file headers are semibold, a face no other code twin draws through `NTypography`.
  - Speed of `patch-view-empty`: four small boxes, where the web draws a few `<div>`s.
  - `PatchViewTests.inStack`, then by hand the story's long patch: it must scroll inside its 160 points, and the words
    must not move when the pointer enters.
- PR: #223 (draft, into `feat/GM-146-swift-ui-library`).
