# Part 4: OptionList

## Goal

`NOptionList`, the Swift twin of the web `OptionList`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/OptionList.md` and `ui/web/src/lib/components/OptionList.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).
- The closest twin registers in `ChromeNode.swift` and `StoriesChrome.swift` (checked 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NOptionList.swift` (new; a `Layout/NOptionListLook.swift`
  or `Paint` file only if the component draws in one canvas, as the pattern does), a case for `OptionList` in
  `Sources/NibtreeShowcase/Parity/Groups/ChromeNode.swift`, a story in `Sources/NibtreeShowcase/StoriesChrome.swift`,
  `parity/OptionList.json` (scenarios from the web story's states, light and dark),
  `Tests/NibtreeUITests/OptionListTests.swift`,
  and a line for OptionList in `docs/wiki/developer/Swift-UI-Library.md` where the other twins are listed.
- Names: `NOptionList`, its props named after the web `$props()` of `ui/web/src/lib/components/OptionList.svelte`
  (same names, Swift case), test suite `OptionListTests`.
- Pattern to copy: `Components/NChoiceList.swift` and `Tests/NibtreeUITests/ChoiceListTests.swift` (a list of choices).
- Keep each file at most 300 lines and 120 columns; split into Look and Paint files as NFileRow does.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-option-list`
   - branch `feat/GM-215-swift-option-list`
2. Write `NOptionList` as the Code section says, with its story, scenarios in
   `parity/OptionList.json`, tests, and the Swift chapter lines it names.
   Run `bun run ui:swift:coverage` and `bun run format`.
3. Commit as `feat:[GM-215] Swift twin of OptionList`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with OptionList's scenarios at 99% or better and
  faster than web.
- `bun run ui:swift:coverage` no longer lists OptionList, and the PR has no conflicts.
- `results/part-04.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for OptionList's scenarios, committed on the part branch.

## Review before ending

- Compare two of OptionList's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
