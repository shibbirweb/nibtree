# Part 58: Test everything

## Goal

Every macOS check passes on the common branch `feat/GM-146-swift-ui-library`: build, tests, stories and match (99% or
better in light and dark). Speed (faster than web, `ci-baseline.md` rows aside) is paused (D17): what is left of it is
listed in `results/part-58.md`.

## Read first

- `README.md` (rules, D8, D12, D13) and `ci-baseline.md`.
- The Left and Open questions lines of every `results/part-NN.md`.

## Known facts

- Parts 8 to 57 were written without a Swift compiler, so expect compile errors first.
- `BulletListTests` (part 5) never ran in CI before its merge. OptionList's and FontSample's one speed re-run, and
  PaneRow's, had not finished (`zoom-bar-fitted`, `iconbutton-sizes`, `zoom-badge-closed`, `split-handle-dragging`).
- `NStackLayout` changed in part 10 and `NRow`, `NFileRow` and `NSidebarRow` in part 13: check the older scenarios that
  use them first, in match and speed.
- Gaps no part owns: `NRow` does not shorten a long `NText(truncate:)` (part 13); the toast timers have no Swift store
  and VoiceOver does not announce a toast (part 12).
- Reported by part 15, for the owner: the web `ListBox` may squash fixed-height rows past `maxHeight` before it scrolls
  (its children can shrink). The Swift rows keep their height.

## Code

- No new component. Fix the component a failure names, in its own files; one commit per component.

## Steps

Work on `feat/GM-215-swift-test-everything` with a draft PR into the common branch (D16). Read each failing job's log
whole and fix every error it shows, and the same mistake in other files, before the next push: a round takes long.

1. Build: "Swift UI library (build, test)" compiles, then its tests pass and every story renders.
2. Match: fix every scenario under 99% in "Swift UI parity (match)", simplest components first.
3. (Paused, D17.) Speed: fix every scenario slower than web in "Swift UI parity (speed)" outside the baseline (one
   re-run, D8).

After each stage, write it in `results/part-58.md`. If the session has grown long by then, stop there with
`Part 58 blocked: stage N passed`: a new session goes on from the results file.

- Never pass a check by weakening it: no lower threshold, no removed or loosened scenario or test, no new baseline
  row, no warning turned off. A scenario that cannot match gets a line in the results file for the advisor.
- A bug that is in the web component stays as it is and is listed.

### Stage 3 in rounds (advisor, 2026-12-24)

- First give CI a short list: the speed jobs time only the scenario ids in a file of this branch while it exists. Put
  the slow ones in it, plus about ten that pass, as a check on the runner. Match, build and tests stay complete.
- Look for what the slow ones share before fixing any: about 25 are `-empty` or nearly so, and cost 20 to 100 ms more
  than the web. Measure it in CI (the same component with parts of its body left out), do not guess. One fix in a
  shared part is worth more than many in single components.
- A fix keeps what the component does: no focus, hover, key or VoiceOver support left out only while it is timed.
- Drop a scenario from the list once it is clearly faster. At the end delete the file and its code, and let one full
  run of all three speed jobs decide.
- `reorder-list-groups` stays open meanwhile: try the exact `NStack` height once, together with a speed push.

### Stage 3, next session (advisor, 2026-12-25)

The rule "faster than web" stands; whether nearly empty scenarios count is asked of the owner. Do what holds either way:

1. First delete `speed-ids.txt` and its code, bring back the three speed jobs (match stays in three), and push. That
   full run times the 635 again after the rewrites. Do not push while it runs.
2. Meanwhile write, without pushing, the next cuts for scenarios that draw something and lose by up to about 25%
   (SplitGrid, Dialog, Tree, AppShell, TerminalScreen, DataTable, List, MediaView). Leave the empty ones.
3. Read the full run. A scenario that was faster before and loses now is a regression from the rewrites: fix it first.
   Then push all of it at once, for a second full run, and one re-run of what lost (D8).
4. Not now: a focus through an AppKit view (option 2), and any change to the rule or `ci-baseline.md`.

End with `Part 58 done:` if only scenarios for the owner's decision are left, and list them by component: Swift and web
ms, ms per copy, and what it draws (nothing, a message, or real content).

## Done when

- The Swift build job, the three match jobs and the two frontend jobs pass on one commit of the branch. Speed is paused
  (D17), so the stage 3 steps above no longer apply.
- `results/part-58.md` lists each fix, the run ids, what is left on speed, and what only a try by hand can show.

## Review before ending

- Compare three match lines with the run log they came from.
