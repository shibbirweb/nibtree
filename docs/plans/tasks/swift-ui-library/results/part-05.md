# Part 5 results: BulletList

- Done: `NBulletList`, the Swift twin of the web `BulletList`. Plain texts and their bullets are drawn by one
  canvas, long items wrapping beside the bullet. With the `item` builder, one canvas draws the bullets and each
  item's views follow each other on a baseline like CSS inline content, in lines at least as high as the list's own.
  `emptyText` is a dim bulleted item. Also its story, four parity scenarios, `BulletListTests` (5 tests), the new
  `ListsNode` harness group for the list parts to come, and a web adapter (`item` slot with `$value`).
- Left: the build, test and match results. macOS runners never took those jobs on `5380ba16` (cancelled twice), so
  the first ones come from the CI run of the commit with this file.
- Decisions: none new. The bullet follows WebKit's `RenderListMarker` source (safari-7620 branch): with the font's
  whole ascent `a` and `o = a * 2 / 3`, the disc is `(o + 1) / 2` wide, `o + 7` left of the text and
  `3 * (a - o) / 2` below the ascent's top, all in whole numbers. The chapter on WebKit's rules could list it (D10).
- Files: `ui/swift/Sources/NibtreeUI/Components/NBulletList.swift`,
  `ui/swift/Sources/NibtreeUI/Layout/NBulletListLook.swift` (marker, font, plain form),
  `ui/swift/Sources/NibtreeUI/Layout/NBulletBuilt.swift` (builder form),
  `ui/swift/Sources/NibtreeShowcase/Parity/Groups/ListsNode.swift`, `Parity/ScenarioView.swift` (registered),
  `ui/swift/Sources/NibtreeShowcase/StoriesLists.swift`, `Stories.swift`, `ui/swift/parity/BulletList.json`,
  `ui/swift/Tests/NibtreeUITests/BulletListTests.swift`, `ui/web/src/native/adapters/BulletList.svelte`.
- Open questions:
  - A builder item whose own `NText` wraps keeps that text's line height; on the web the list's airy line height
    holds for every line. Plain items wrap at the right height, so long texts belong there.
  - A builder item breaks between its views, not inside one that would still fit partly on the line, as the web does.
- PR: #218 (draft, into `feat/GM-146-swift-ui-library`), which is merged in at `8feb0ea9`.
- CI lines for BulletList (run 51305234025, head `5380ba16`):
  - Speed, attempt 2 (job 158645808739, 272 of 275 pass):
    - `ok bullet-list-plain 32.5 ms vs web 62.0 ms`
    - `ok bullet-list-mono 113.4 ms vs web 159.0 ms`
    - `ok bullet-list-wraps 24.1 ms vs web 39.0 ms`
    - `ok bullet-list-empty 25.4 ms vs web 35.0 ms`
  - Speed failures, none in BulletList: `fieldset-dim`, `toolbar-boxed-bars` and `zoom-bar-actual` are baseline rows.
    `toolbar-rail-conflict` failed on attempt 1 (393.1 vs 389.0 ms) and passed on 2; `zoom-bar-fitted` passed on 1
    (91.4 vs 95.0) and failed on 2 (82.9 vs 77.0). Both count as passed on this commit (D8).
