# Part 46: MarkdownView

## Goal

`NMarkdownView`, the Swift twin of the web `MarkdownView`, with its story, parity scenarios and tests: written for a
99% match in light and dark and faster than the web twin, which part 58 checks. Other components come in their own
parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/MarkdownView.md` and `ui/web/src/lib/components/MarkdownView.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NMarkdownView.swift`, with its sizes and drawing in
  `Layout/NMarkdownViewLook.swift` and pure logic in `Logic/` when it has any; a harness case in
  `Sources/NibtreeShowcase/Parity/Groups/` and a story in `Sources/NibtreeShowcase/Stories*.swift` (web group:
  Editor; a new file when one nears 300 lines); `parity/MarkdownView.json`;
  `Tests/NibtreeUITests/MarkdownViewTests.swift`; a web adapter in `ui/web/src/native/adapters/` only when JSON
  cannot hold a prop or snippet.
- Web logic it imports (port only what is missing in `Logic/`): `markdownTasks`.
- Pattern to copy: the finished twin nearest in kind; read it, its look file, its harness case and its results file.
- Same props, names, defaults and presets as the web component; sizes and colors only from the generated tokens.
- Scenarios: every variant and state the web doc lists, plus long text and empty data. Tests: the pure logic first.
- A part too big for one session stops with `Part 46 blocked: split` and says where to cut (D5).

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-markdown-view`
   - branch `feat/GM-215-swift-markdown-view`
2. Write `NMarkdownView` as the Code section says, with its story, scenarios in
   `parity/MarkdownView.json` and tests. Run no check, test or lint here: CI does (README rules).
3. Commit as `feat:[GM-215] Swift twin of MarkdownView`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for its frontend jobs.
4. Fix what fails in the two frontend jobs, and read the Swift code once more as the compiler would (README rules):
   no macOS job runs before part 58.
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- Both frontend jobs pass on the PR's head commit, and the Swift code was read once more (README rules).
- `parity/MarkdownView.json` exists (that is what coverage counts), and the PR has no conflicts.
- `results/part-46.md` holds Done, Left, Decisions, Files, Open questions, the PR number and what
  part 58 should look at first, committed on the part branch.

## Review before ending

- Compare the prop list with the web component's `$props()`, and two sizes with the generated tokens.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
