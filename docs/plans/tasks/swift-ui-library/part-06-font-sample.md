# Part 6: FontSample

## Goal

`NFontSample`, the Swift twin of the web `FontSample`, with its story, parity scenarios and tests:
99% or better match in light and dark and faster than the web twin, in CI. Other components come in their own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/FontSample.md` and `ui/web/src/lib/components/FontSample.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NFontSample.swift` and `Layout/NFontSampleLook.swift` (new),
  a case for `FontSample` in `Sources/NibtreeShowcase/Parity/Groups/EditorNode.swift`, a story (group Editor) in
  `Sources/NibtreeShowcase/StoriesNavigation.swift`, `parity/FontSample.json`,
  `Tests/NibtreeUITests/FontSampleTests.swift`.
- Names: `NFontSample` with `lines: [NSampleLine]`, `label`, `variant` (`.editor`, `.terminal`), `fontFamily`,
  `fontSize`, `fontWeight`, `boldWeight`, `letterSpacing`, `lineHeight`, `ligatures`; `NSampleLine` (`text`, `dim`,
  `parts`) and `NSamplePart` (`text`, `dim`, `bold`). Suite `FontSampleTests`. The numbers are user settings (data),
  so they stay numbers, as on the web.
- Pattern to copy: `Components/NHighlightText.swift` (runs in one canvas) and `Components/NChip.swift`
  (`fontFamily` as data through `NTypography.FontKey`).
- Facts: padding is `GMFontSampleTokens`; border `borderStrong`, control radius, editor background. The editor
  variant uses the sample line height; the terminal one is `lineHeight` times the font's normal line. A line with
  no text is one blank line. `ligatures: false` turns off `liga` and `calt` on every run. Long lines never wrap:
  the box scrolls sideways, so make the scroll view only when a line is wider than the box.
- Scenarios use Menlo, which every macOS runner has (JetBrains Mono may be missing there): editor lines with a dim
  one, terminal lines with parts, dim and bold, ligatures off, letter spacing with a weight.

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-font-sample`
   - branch `feat/GM-215-swift-font-sample`
2. Write `NFontSample` as the Code section says, with its story, scenarios in
   `parity/FontSample.json` and tests. Run no check, test or lint here: CI does (README rules).
3. Commit as `feat:[GM-215] Swift twin of FontSample`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for CI on it.
4. Fix what fails in the Swift UI CI (compile errors included), commit, push, wait again. Clean stop point: after
   a push whose CI is still running (say which run in the results file).
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- The Swift UI CI passes on the PR's head commit (README rules), with FontSample's scenarios at 99% or better and
  faster than web.
- `parity/FontSample.json` exists (that is what coverage counts), and the PR has no conflicts.
- `results/part-06.md` holds Done, Left, Decisions, Files, Open questions, the PR number and the CI
  match and speed lines for FontSample's scenarios, committed on the part branch.

## Review before ending

- Compare two of FontSample's CI lines with the run log they came from.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
