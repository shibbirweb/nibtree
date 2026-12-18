# Part 3: Notification

## Goal

`NNotification`, the Swift twin of the web `Notification`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/Notification.md` and `ui/web/src/lib/components/Notification.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).
- The closest twin registers in `FeedbackNode.swift` and `StoriesFeedback.swift` (checked 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NNotification.swift` (new; a `Layout/NNotificationLook.swift`
  or `Paint` file only if the component draws in one canvas, as the pattern does), a case for `Notification` in
  `Sources/NibtreeShowcase/Parity/Groups/FeedbackNode.swift`, a story in
  `Sources/NibtreeShowcase/StoriesFeedback.swift`,
  `parity/Notification.json` (scenarios from the web story's states, light and dark),
  `Tests/NibtreeUITests/NotificationTests.swift`,
  and a line for Notification in `docs/wiki/developer/Swift-UI-Library.md` where the other twins are listed.
- Names: `NNotification`, its props named after the web `$props()` of `ui/web/src/lib/components/Notification.svelte`
  (same names, Swift case), test suite `NotificationTests`.
- Pattern to copy: `Components/NNotice.swift` with `Layout/NNoticeLook.swift` (a feedback box with icon, title and
  text).
- Keep each file at most 300 lines and 120 columns; split into Look and Paint files as NFileRow does.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-notification`
   - branch `feat/GM-215-swift-notification`
2. Write `NNotification` as the Code section says, with its story, scenarios in
   `parity/Notification.json`, tests, and the Swift chapter lines it names.
   Run `bun run ui:swift:coverage` and `bun run format`.
3. Commit as `feat:[GM-215] Swift twin of Notification`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with Notification's scenarios at 99% or better and
  faster than web.
- `bun run ui:swift:coverage` no longer lists Notification, and the PR has no conflicts.
- `results/part-03.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for Notification's scenarios, committed on the part branch.

## Review before ending

- Compare two of Notification's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
