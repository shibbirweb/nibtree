# Part 58: Test everything

## Goal

Every macOS check passes on the common branch `feat/GM-146-swift-ui-library`: build, tests, stories, match (99% or
better in light and dark) and speed (faster than web, `ci-baseline.md` rows aside).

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

1. Push to the common branch and read "Swift UI library (build, test)" on #44. Fix compile errors file by file until
   it builds, then the tests and stories.
2. Read "Swift UI parity (match)" and fix every scenario under 99%, simplest components first.
3. Read "Swift UI parity (speed)" and fix every scenario slower than web outside the baseline (one re-run, D8).

## Done when

- The three Swift jobs pass on one commit of the common branch, as the README's baseline rule counts it.
- `results/part-58.md` lists each fix and the run ids.

## Review before ending

- Compare three match and three speed lines with the run log they came from.
