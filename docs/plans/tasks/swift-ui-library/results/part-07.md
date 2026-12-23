# Part 7 results: PaneRow

- Done: `NPaneRow`, the Swift twin of the web `PaneRow`. One layout places the panes by their shares; one canvas
  draws the lines between them and the focused pane's accent line, above the content and under the handles. The
  `NResizeHandle`s are made only once the pointer enters the row (or for VoiceOver, or a forced state). Also its
  story, five parity scenarios, `PaneRowTests` (8 tests on the share math), the harness case and a web adapter where
  `resizable` stands for `onresize` and each pane draws the slot named after its key. All five scenarios match at
  100% and are faster than web; build and tests pass.
- Left: nothing for PaneRow. CI on the commit with this file was not awaited when it was written.
- Decisions: none new. Two small differences from the Code section:
  - `NPaneShare` is a protocol (`key`, `share`), so `panes` is `[Pane]` and the app passes its own pane type.
  - One more scenario, `pane-row-dragging`. A forced state must be listed in the web doc, so PaneRow's doc now has
    `states: ["hover", "dragging"]`, like SplitPane's; its handles draw both the same way.
- Files (under `ui/swift` unless said): `Sources/NibtreeUI/Components/NPaneRow.swift`,
  `Sources/NibtreeUI/Layout/NPaneRowLayout.swift`, `Sources/NibtreeUI/Components/NSplitPane.swift` (`paneFrame` is no
  longer `fileprivate`), `Sources/NibtreeShowcase/Parity/Groups/LayoutNode.swift` (the case),
  `Sources/NibtreeShowcase/Parity/Groups/LayoutPaneRow.swift`, `Sources/NibtreeShowcase/StoriesLayout.swift`,
  `parity/PaneRow.json`, `Tests/NibtreeUITests/PaneRowTests.swift`, `ui/web/src/native/adapters/PaneRow.svelte`,
  `ui/web/src/lib/docs/layouts.ts` and `ui/web/docs/components/PaneRow.md` (the states).
- Open questions:
  - Speed: the speed job also fails on scenarios this part does not touch. Baseline rows: `fieldset-dim`,
    `toolbar-boxed-bars`, `zoom-bar-actual`. Not rows: `zoom-bar-fitted` (105.6 vs 104.0 ms in run 51308291008, 89.6
    vs 73.0 in 51376790090) and `split-handle-dragging` (20.1 vs 20.0 ms, once). The one re-run of D8 was cancelled
    for lack of a runner (job 158783428791), so the run on this file's commit stands in for it.
  - Dragging, double-click and VoiceOver on the handles were not tried by hand: no app runs on this laptop.
  - A comment in `Parity/Groups` must not quote a harness case (`case "Name":`): the prop check can find it before the
    real one (run 51305268716). `FeedbackNotification.swift` still has one, which passes only by file order.
- PR: #219 (draft, into `feat/GM-146-swift-ui-library`); `origin/feat/GM-146-swift-ui-library` (`1bfb4bf0`) merged in.
- CI lines for PaneRow (run 51376790090, head `2278fd0d`):
  - Match (job 158735787808, 276 of 276 pass):
    - `ok pane-row-focused 100.00% (same spot 100.00%)`
    - `ok pane-row-shares 100.00% (same spot 100.00%)`
    - `ok pane-row-alone 100.00% (same spot 100.00%)`
    - `ok pane-row-hover 100.00% (same spot 100.00%)`
    - `ok pane-row-dragging 100.00% (same spot 100.00%)`
  - Speed (job 158735788025, 272 of 276 pass):
    - `ok pane-row-focused 71.3 ms vs web 99.0 ms`
    - `ok pane-row-shares 90.5 ms vs web 144.0 ms`
    - `ok pane-row-alone 39.3 ms vs web 52.0 ms`
    - `ok pane-row-hover 86.0 ms vs web 209.0 ms`
    - `ok pane-row-dragging 90.2 ms vs web 201.0 ms`
  - Swift UI library (build, test): success, 157 tests (job 158735787328). Frontend and Windows frontend: success.
- Earlier runs: 51305268716 (`f0557582`): the prop check, above; 51308291008 (`b193c6eb`): most macOS jobs cancelled
  twice for lack of a runner, speed ran once (PaneRow faster in all five).
