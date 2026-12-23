# Part 5: BulletList

## Goal

`NBulletList`, the Swift twin of the web `BulletList`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/BulletList.md` and `ui/web/src/lib/components/BulletList.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NBulletList.swift` (new; a `Layout/NBulletListLook.swift`
  if needed), `Sources/NibtreeShowcase/Parity/Groups/ListsNode.swift` (new group, as the other group files are at
  the line limit and the next wave is lists) with a case for `BulletList`, registered in `Parity/ScenarioView.swift`
  the way `EditorNode` is, `Sources/NibtreeShowcase/StoriesLists.swift` (new) added to `Stories.all` in
  `Stories.swift`, `parity/BulletList.json`, `Tests/NibtreeUITests/BulletListTests.swift`, and the web adapter
  `ui/web/src/native/adapters/BulletList.svelte`.
- Names: `NBulletList<Item, Content: View>` with `items`, `label`, `emptyText` and an `item` `@ViewBuilder`; suite
  `BulletListTests`. Add a plain-text form (items are strings, no builder) drawn in one canvas if the builder form
  loses on speed, as `NDescriptionList` does with `NDescriptionPlain`.
- Pattern to copy: `Components/NDescriptionList.swift` (builder per item, layout, plain form), the `DescriptionList`
  case in `Groups/LayoutNode.swift` and `ui/web/src/native/adapters/DescriptionList.svelte` (`$value` template).
- Facts: indent is `GMBulletListTokens.indent`; text is code-small size with the airy line height; the bullet is
  WebKit's `disc` marker, drawn in the text color (`Swift-UI-WebKit.md` has the drawing notes); `emptyText` is a
  bulleted dim item. Long items wrap beside the bullet, never under it.
- Scenarios: plain items, items with a mono Text, a long wrapping item in a narrow box, empty with `emptyText`.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-bullet-list`
   - branch `feat/GM-215-swift-bullet-list`
2. Write `NBulletList` as the Code section says, with its story, scenarios in
   `parity/BulletList.json` and tests. Run no check, test or lint here: CI does (README rules).
3. Commit as `feat:[GM-215] Swift twin of BulletList`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with BulletList's scenarios at 99% or better and
  faster than web.
- `parity/BulletList.json` exists (that is what coverage counts), and the PR has no conflicts.
- `results/part-05.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for BulletList's scenarios, committed on the part branch.

## Review before ending

- Compare two of BulletList's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
