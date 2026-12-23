# Part 47: MarkdownPreview

## Goal

`NMarkdownPreview`, the Swift twin of the web `MarkdownPreview`, with its story, parity scenarios and tests: written
for a 99% match in light and dark and faster than the web twin, which part 58 checks. Other components come in their
own parts.

## Read first

- `README.md` (rules, the CI gate).
- `ci-baseline.md` (known CI failures).
- `ui/web/docs/components/MarkdownPreview.md` and `ui/web/src/lib/components/MarkdownPreview.svelte`.
- The Swift files the Code section names as the pattern to copy.

## Known facts

- No Swift twin yet (`bun run ui:swift:coverage`, 2026-12-18).

## Code

- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NMarkdownPreview.swift`, with its sizes and drawing in
  `Layout/NMarkdownPreviewLook.swift` and pure logic in `Logic/` when it has any; a harness case in
  `Sources/NibtreeShowcase/Parity/Groups/` and a story in `Sources/NibtreeShowcase/Stories*.swift` (web group:
  Editor; a new file when one nears 300 lines); `parity/MarkdownPreview.json`;
  `Tests/NibtreeUITests/MarkdownPreviewTests.swift`; a web adapter in `ui/web/src/native/adapters/` only when JSON
  cannot hold a prop or snippet.
- Built from: `NRichEditorHost`. Use their Swift twins, do not redraw them.
- Web logic it imports (port only what is missing in `Logic/`): `highlight`, `links`, `previewDom`,
  `previewScrollSync`, `themeWatch`.
- Pattern to copy: the finished twin nearest in kind; read it, its look file, its harness case and its results file.
- Same props, names, defaults and presets as the web component; sizes and colors only from the generated tokens.
- Scenarios: every variant and state the web doc lists, plus long text and empty data. Tests: the pure logic first.
- A part too big for one session stops with `Part 47 blocked: split` and says where to cut (D5).

## Steps

1. Work in the worktree and branch the advisor made, and do not build or test locally:
   - worktree `/Users/shibbir/prefetch/git-merger/swift-markdown-preview`
   - branch `feat/GM-215-swift-markdown-preview`
2. Write `NMarkdownPreview` as the Code section says, with its story, scenarios in
   `parity/MarkdownPreview.json` and tests. Run no check, test or lint here: CI does (README rules).
3. Commit as `feat:[GM-215] Swift twin of MarkdownPreview`, push, and open a draft PR into
   `feat/GM-146-swift-ui-library` titled the same. Wait for its frontend jobs.
4. Fix what fails in the two frontend jobs, and read the Swift code once more as the compiler would (README rules):
   no macOS job runs before part 58.
5. Before the last push, `git merge origin/feat/GM-146-swift-ui-library` and resolve conflicts (shared story
   and node lists: keep both sides), so the PR merges cleanly.

## Done when

- Both frontend jobs pass on the PR's head commit, and the Swift code was read once more (README rules).
- `parity/MarkdownPreview.json` exists (that is what coverage counts), and the PR has no conflicts.
- `results/part-47.md` holds Done, Left, Decisions, Files, Open questions, the PR number and what
  part 58 should look at first, committed on the part branch.

## Review before ending

- Compare the prop list with the web component's `$props()`, and two sizes with the generated tokens.
- Do not edit README Status or Handoff: the advisor ticks the part after merging the PR.
