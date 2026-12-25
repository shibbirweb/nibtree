# Part 7: PaneRow

## Goal

`NPaneRow`, the Swift twin of the web `PaneRow`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/PaneRow.md` and `ui/web/src/lib/components/PaneRow.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NPaneRow.swift` (new) and `Layout/NPaneRowLayout.swift` (new:
  the share math and the `Layout`), a case for `PaneRow` in `Sources/NibtreeShowcase/Parity/Groups/LayoutNode.swift`
  with its props in a new `Groups/LayoutPaneRow.swift` (`FeedbackNotification.swift` is the pattern: LayoutNode is
  near the line limit), a story in `Sources/NibtreeShowcase/StoriesLayout.swift`, `parity/PaneRow.json`,
  `Tests/NibtreeUITests/PaneRowTests.swift`, and the web adapter `ui/web/src/native/adapters/PaneRow.svelte`.
- Names: `NPaneRow<Pane, Content: View>` with `panes: [NPaneShare]` (`key`, `share`), `focused`, `resizeLabel`,
  `onresize: ((Int, Double, Double) -> Void)?` (index, share, smallest share) and a `pane` `@ViewBuilder` given the
  pane and its index. Suite `PaneRowTests`, mostly on the share math.
- Pattern to copy: `Components/NSplitPane.swift` with `Layout/NSplitLayouts.swift` (measured length, one canvas for
  lines, `NResizeHandle` made only once the pointer enters) and `ui/web/src/native/adapters/SplitPane.svelte`.
- Facts: widths are shares of the total (a total of 0 counts as 1), the smallest width is `GMPanelMin.pane`. Every
  pane after the first has a `borderStrong` line inside its left edge. The focus line (`GMPaneRowTokens.focusLine`,
  accent) shows only with more than one pane and is drawn above the pane's content. The web fills its parent
  (`position: absolute`), so every scenario needs `width` and `height`, as `SplitPane.json` has.
- Scenarios: two equal panes with one focused, three panes with shares 1, 1, 2, one pane focused (no line), and
  resizable with a forced hover, as `split-pane-hover` does.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-pane-row`
   - branch `feat/GM-215-swift-pane-row`
2. Write `NPaneRow` as the Code section says, with its story, scenarios in
   `parity/PaneRow.json` and tests. Run no check, test or lint here: CI does (README rules).
3. Commit as `feat:[GM-215] Swift twin of PaneRow`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with PaneRow's scenarios at 99% or better and
  faster than web.
- `parity/PaneRow.json` exists (that is what coverage counts), and the PR has no conflicts.
- `results/part-07.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for PaneRow's scenarios, committed on the part branch.

## Review before ending

- Compare two of PaneRow's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
