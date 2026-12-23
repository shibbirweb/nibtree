# Part 6 results: FontSample

- Done: `NFontSample`, the Swift twin of the web `FontSample`, with `NSampleLine` and `NSamplePart`. One canvas draws
  the box and every line, laid out with Core Text; `ViewThatFits` makes a scroll view only when a line is wider than
  the box. Samples with the same props share one laid-out look. Also its story, four parity scenarios,
  `FontSampleTests` (7 tests) and the harness case. No web adapter was needed.
- Left: nothing for FontSample.
- Decisions:
  - One file more than the Code section lists: `Theme/NSampleFont.swift` picks the face. `NTypography.FontKey` knows
    only the tokens' four weights and falls to the system font for a missing family, but these settings take any CSS
    weight and font list. It follows CSS font matching: the nearest installed face, or the weight axis of a variable
    font.
  - `fontWeight` and `boldWeight` are `Int`; the other numbers are `Double`.
  - Besides Menlo, the scenarios use Helvetica Neue (also on every macOS) for light and medium faces and real
    ligatures, which Menlo does not have.
- Files: `ui/swift/Sources/NibtreeUI/Components/NFontSample.swift`,
  `ui/swift/Sources/NibtreeUI/Layout/NFontSampleLook.swift` (look, drawing, layout),
  `ui/swift/Sources/NibtreeUI/Theme/NSampleFont.swift`,
  `ui/swift/Sources/NibtreeShowcase/Parity/Groups/EditorNode.swift`,
  `ui/swift/Sources/NibtreeShowcase/StoriesNavigation.swift`, `ui/swift/parity/FontSample.json`,
  `ui/swift/Tests/NibtreeUITests/FontSampleTests.swift`.
- Open questions:
  - Differences from the web that no scenario shows: a line that overflows scrolls under macOS's own scroll bar,
    where the web's bar adds 10 px below the lines; the words cannot be selected; a family with no bold face gets no
    synthetic bold.
  - `zoom-badge-closed` (NZoomBadge, not touched here) failed speed once: Swift 12.9 / web 11.0 ms. It is not in
    `ci-baseline.md`. Its re-run on the same commit was cancelled before it started, so the run on the commit with
    this file decides.
  - macOS arm64 runners were short on 2026-12-23: three Swift jobs were cancelled without running. Re-run them.
- PR: #220 (draft, into `feat/GM-146-swift-ui-library`), with the integration branch at `3de2627e` merged in.
- CI lines for FontSample (run 51305352358):
  - Match (attempt 2, job 158615850348, 275 of 275 pass):
    - `ok font-sample-editor 100.00% (same spot 100.00%)`
    - `ok font-sample-terminal 100.00% (same spot 100.00%)`
    - `ok font-sample-no-ligatures 100.00% (same spot 100.00%)`
    - `ok font-sample-spacing 99.98% (same spot 99.61%)`
  - Speed (attempt 1, job 158490502304; the only failure is `zoom-badge-closed`, above):
    - `ok font-sample-editor 38.7 ms vs web 60.0 ms`
    - `ok font-sample-terminal 41.1 ms vs web 71.0 ms`
    - `ok font-sample-no-ligatures 36.8 ms vs web 66.0 ms`
    - `ok font-sample-spacing 39.8 ms vs web 80.0 ms`
  - Swift UI library (build, test): success (attempt 2, job 158615850381, 156 tests).
