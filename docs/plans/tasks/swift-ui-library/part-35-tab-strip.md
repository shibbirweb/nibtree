# Part 35: TabStrip

## Goal

`NTabStrip`, the Swift twin of the web `TabStrip`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/TabStrip.md` and `ui/web/src/lib/components/TabStrip.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

To be written just before this part starts.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-tab-strip`
   - branch `feat/GM-215-swift-tab-strip`
2. Write `NTabStrip` as the Code section says, with its story, scenarios in
   `parity/TabStrip.json`, tests, and the Swift chapter lines it names.
   Run `bun run ui:swift:coverage` and `bun run format`.
3. Commit as `feat:[GM-215] Swift twin of TabStrip`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with TabStrip's scenarios at 99% or better and
  faster than web.
- `bun run ui:swift:coverage` no longer lists TabStrip, and the PR has no conflicts.
- `results/part-35.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for TabStrip's scenarios, committed on the part branch.

## Review before ending

- Compare two of TabStrip's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
