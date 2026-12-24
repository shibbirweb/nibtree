# swift-ui-library The rest of the Swift UI library

Build the Swift twin of every web component that has none yet (56), one component per part, each matching its
web twin and faster, gated by the Swift UI jobs on GitHub CI. The native app itself (Nibtree Native) is a later
plan.

The work is split into short parts. Run each part in its own new session so the context stays small.

## How to start a part

The advisor (the session in `/Users/shibbir/Personal/git-merger`) starts each part in a new session by itself,
checks it from these files and CI, merges it once the frontend jobs pass, and starts the next one. One component
part runs at a time, in its own worktree (D13, D14).

To start a part by hand, start a new session in the part's worktree (Steps of the part file) with one line:

```
Continue swift-ui-library part N from docs/plans/tasks/swift-ui-library/README.md.
```

The session then:

1. Reads this README (rules, formats, Status, Handoff).
2. Reads `part-NN-*.md` and only the files that part lists under "Read first".
3. Does the steps in order and writes its handoff to `results/part-NN.md` (component parts) or README
   Handoff (part 1). Only the advisor ticks Status.
4. Stops. It does not start the next part. Its last message starts with `Part N done: <one fact>` or
   `Part N blocked: <reason>`.

From split-plan-skill a part session needs only its runner checklist,
`.claude/skills/split-plan-skill/references/running-a-part.md`.

This plan runs in delivery mode: every session also follows
`.claude/skills/split-plan-skill/references/delivery-mode.md`, the section for its role.

## Base

| What | Value | Checked |
|---|---|---|
| Repository | `shibbirweb/nibtree`, worktree `/Users/shibbir/prefetch/git-merger/native` | 2026-12-18 |
| Branch | `feat/GM-146-swift-ui-library` (integration) at `88afc054`, develop merged in | 2026-12-18 |
| Part branches | `feat/GM-215-swift-<slug>` from the integration head, worktree `../swift-<slug>` | 2026-12-18 |
| Commits | `<type>:[GM-215] <summary>` (feat, fix, docs, test, chore); no Co-Authored-By | 2026-12-18 |
| Pull request | #44 (integration into `develop`); each part opens a draft PR into the integration branch | 2026-12-18 |
| CI | every part: its PR runs CI; wait for the Swift UI jobs, fix what the part broke | 2026-12-18 |

Conventions for Swift twins: `docs/wiki/developer/Swift-UI-Library.md`, `Swift-UI-Parity.md`,
`Swift-UI-Speed.md` and the other `Swift-UI-*.md` chapters. Session notes: `docs/plans/swift-resume.md`
(untracked, local).

## Rules for every part

- Follow `CLAUDE.md` and the line standard: every file at most 120 columns and 300 lines (split files, generated
  data too).
- **Never build, test, lint or check on this laptop** (this overrides the "before reporting done" list in
  `CLAUDE.md`): no `swift build` or `swift run`, no `bun run` check, test, format, `ui:swift*` or wiki check, no
  `cargo`, not the app. GitHub CI does all of it. Locally allowed: editing, git and gh, and
  `bun --bun prettier --write <file>` on the JSON and Svelte files the part itself wrote.
- Never run `cargo fmt` or `rustfmt`. Never post global mouse or key events to test UI.
- Commit only to your part's branch (part 1: the integration branch). The only merge allowed is
  `git merge origin/feat/GM-146-swift-ui-library` into your part branch. Never rewrite history, never force
  push. The advisor merges part PRs into the integration branch.
- Push after each commit, then wait for the two frontend jobs on it: "Frontend (check + Vitest)" and "Windows frontend
  (check + Vitest)". Fix what this part broke. The macOS Swift jobs are skipped on component PRs (D13), so nothing
  compiles the Swift code before part 58: say "not compiled" in the results file, never "passes".
- Because of that, read your Swift code once more before the last push, as the compiler would (warnings are errors):
  every name, argument label, order and access level you use exists in the file that declares it; imports, generics,
  `@MainActor` and `Sendable` fit; every switch is complete; no unused values. Then read it against the web CSS.
- Aim at 99% match in light and dark and faster than web, with the patterns of the finished twins. Part 58 checks it.
- Never commit `.claude/` or the untracked `docs/plans/*.md` notes.
- No em-dash characters in any file.

## Shared result files

| File | Written by | What it holds |
|---|---|---|
| `ci-baseline.md` | part 1 | Checks and speed scenarios that fail before any new component |
| `results/part-NN.md` | each component part | Its handoff: Done, Left, Decisions, Files, Open questions, CI lines |

### `ci-baseline.md` row

| Column | Meaning |
|---|---|
| Check | The CI job name, or the speed scenario name |
| Result | What failed, with the times (Swift vs web) for speed |
| Run | The CI run id it was read from |
| Note | Why it is known and not this plan's to fix now |

## Parts

| Part | File | Model | Output |
|---|---|---|---|
| 1 | `part-01-ci-baseline.md` | opus | `ci-baseline.md`, icon fix committed, CI baseline |
| 2 | `part-02-palette-row.md` | opus | NPaletteRow: twin, story, scenarios, tests; Swift CI green |
| 3 | `part-03-notification.md` | opus | NNotification: twin, story, scenarios, tests; Swift CI green |
| 4 | `part-04-option-list.md` | opus | NOptionList: twin, story, scenarios, tests; Swift CI green |
| 5 | `part-05-bullet-list.md` | opus | NBulletList: twin, story, scenarios, tests; Swift CI green |
| 6 | `part-06-font-sample.md` | opus | NFontSample: twin, story, scenarios, tests; Swift CI green |
| 7 | `part-07-pane-row.md` | opus | NPaneRow: twin, story, scenarios, tests; Swift CI green |
| 8 | `part-08-code-block.md` | opus | NCodeBlock: twin, story, scenarios, tests; Swift CI green |
| 9 | `part-09-code-view.md` | opus | NCodeView: twin, story, scenarios, tests; Swift CI green |
| 10 | `part-10-patch-view.md` | opus | NPatchView: twin, story, scenarios, tests; Swift CI green |
| 11 | `part-11-split-button.md` | opus | NSplitButton: twin, story, scenarios, tests; Swift CI green |
| 12 | `part-12-toast-host.md` | opus | NToastHost: twin, story, scenarios, tests; Swift CI green |
| 13 | `part-13-list.md` | opus | NList: twin, story, scenarios, tests; Swift CI green |
| 14 | `part-14-list-region.md` | opus | NListRegion: twin, story, scenarios, tests; Swift CI green |
| 15 | `part-15-list-box.md` | opus | NListBox: twin, story, scenarios, tests; Swift CI green |
| 16 | `part-16-pick-list.md` | opus | NPickList: twin, story, scenarios, tests; Swift CI green |
| 17 | `part-17-reorder-list.md` | opus | NReorderList: twin, story, scenarios, tests; Swift CI green |
| 18 | `part-18-virtual-list.md` | opus | NVirtualList: twin, story, scenarios, tests; Swift CI green |
| 19 | `part-19-tree-row.md` | opus | NTreeRow: twin, story, scenarios, tests; Swift CI green |
| 20 | `part-20-tree.md` | opus | NTree: twin, story, scenarios, tests; Swift CI green |
| 21 | `part-21-table.md` | opus | NTable: twin, story, scenarios, tests; Swift CI green |
| 22 | `part-22-data-table.md` | opus | NDataTable: twin, story, scenarios, tests; Swift CI green |
| 23 | `part-23-window-layer.md` | opus | NWindowLayer: twin, story, scenarios, tests; Swift CI green |
| 24 | `part-24-popover.md` | opus | NPopover: twin, story, scenarios, tests; Swift CI green |
| 25 | `part-25-menu.md` | opus | NMenu: twin, story, scenarios, tests; Swift CI green |
| 26 | `part-26-menu-button.md` | opus | NMenuButton: twin, story, scenarios, tests; Swift CI green |
| 27 | `part-27-choice-menu.md` | opus | NChoiceMenu: twin, story, scenarios, tests; Swift CI green |
| 28 | `part-28-menu-bar.md` | opus | NMenuBar: twin, story, scenarios, tests; Swift CI green |
| 29 | `part-29-crumb-popup.md` | opus | NCrumbPopup: twin, story, scenarios, tests; Swift CI green |
| 30 | `part-30-dialog.md` | opus | NDialog: twin, story, scenarios, tests; Swift CI green |
| 31 | `part-31-command-palette.md` | opus | NCommandPalette: twin, story, scenarios, tests; Swift CI green |
| 32 | `part-32-find-bar.md` | opus | NFindBar: twin, story, scenarios, tests; Swift CI green |
| 33 | `part-33-floating-find-bar.md` | opus | NFloatingFindBar: twin, story, scenarios, tests; Swift CI green |
| 34 | `part-34-peek-panel.md` | opus | NPeekPanel: twin, story, scenarios, tests; Swift CI green |
| 35 | `part-35-tab-strip.md` | opus | NTabStrip: twin, story, scenarios, tests; Swift CI green |
| 36 | `part-36-session-tabs.md` | opus | NSessionTabs: twin, story, scenarios, tests; Swift CI green |
| 37 | `part-37-split-grid.md` | opus | NSplitGrid: twin, story, scenarios, tests; Swift CI green |
| 38 | `part-38-app-header.md` | opus | NAppHeader: twin, story, scenarios, tests; Swift CI green |
| 39 | `part-39-app-shell.md` | opus | NAppShell: twin, story, scenarios, tests; Swift CI green |
| 40 | `part-40-format-toolbar.md` | opus | NFormatToolbar: twin, story, scenarios, tests; Swift CI green |
| 41 | `part-41-commit-graph.md` | opus | NCommitGraph: twin, story, scenarios, tests; Swift CI green |
| 42 | `part-42-image-canvas.md` | opus | NImageCanvas: twin, story, scenarios, tests; Swift CI green |
| 43 | `part-43-media-view.md` | opus | NMediaView: twin, story, scenarios, tests; Swift CI green |
| 44 | `part-44-media-compare.md` | opus | NMediaCompare: twin, story, scenarios, tests; Swift CI green |
| 45 | `part-45-element-host.md` | opus | NElementHost: twin, story, scenarios, tests; Swift CI green |
| 46 | `part-46-markdown-view.md` | opus | NMarkdownView: twin, story, scenarios, tests; Swift CI green |
| 47 | `part-47-markdown-preview.md` | opus | NMarkdownPreview: twin, story, scenarios, tests; Swift CI green |
| 48 | `part-48-markdown-editor.md` | opus | NMarkdownEditor: twin, story, scenarios, tests; Swift CI green |
| 49 | `part-49-rich-editor-host.md` | opus | NRichEditorHost: twin, story, scenarios, tests; Swift CI green |
| 50 | `part-50-code-editor.md` | opus | NCodeEditor: twin, story, scenarios, tests; Swift CI green |
| 51 | `part-51-diff-frame.md` | opus | NDiffFrame: twin, story, scenarios, tests; Swift CI green |
| 52 | `part-52-diff-view.md` | opus | NDiffView: twin, story, scenarios, tests; Swift CI green |
| 53 | `part-53-merge-connector.md` | opus | NMergeConnector: twin, story, scenarios, tests; Swift CI green |
| 54 | `part-54-merge-frame.md` | opus | NMergeFrame: twin, story, scenarios, tests; Swift CI green |
| 55 | `part-55-merge-view.md` | opus | NMergeView: twin, story, scenarios, tests; Swift CI green |
| 56 | `part-56-terminal-screen.md` | opus | NTerminalScreen: twin, story, scenarios, tests; Swift CI green |
| 57 | `part-57-terminal-view.md` | opus | NTerminalView: twin, story, scenarios, tests; Swift CI green |
| 58 | `part-58-test-everything.md` | opus | Every macOS check green on the common branch, fixes included |

## Status

- [x] Plan drafted 2026-12-18.
- [x] Part 1 CI baseline
- [x] Part 2 PaletteRow
- [x] Part 3 Notification
- [x] Part 4 OptionList
- [x] Part 5 BulletList
- [x] Part 6 FontSample
- [x] Part 7 PaneRow
- [x] Part 8 CodeBlock
- [x] Part 9 CodeView
- [x] Part 10 PatchView
- [x] Part 11 SplitButton
- [x] Part 12 ToastHost
- [x] Part 13 List
- [x] Part 14 ListRegion
- [x] Part 15 ListBox
- [x] Part 16 PickList
- [x] Part 17 ReorderList
- [x] Part 18 VirtualList
- [x] Part 19 TreeRow
- [x] Part 20 Tree
- [x] Part 21 Table
- [x] Part 22 DataTable
- [x] Part 23 WindowLayer
- [x] Part 24 Popover
- [x] Part 25 Menu
- [x] Part 26 MenuButton
- [x] Part 27 ChoiceMenu
- [x] Part 28 MenuBar
- [x] Part 29 CrumbPopup
- [x] Part 30 Dialog
- [x] Part 31 CommandPalette
- [x] Part 32 FindBar
- [x] Part 33 FloatingFindBar
- [x] Part 34 PeekPanel
- [x] Part 35 TabStrip
- [x] Part 36 SessionTabs
- [x] Part 37 SplitGrid
- [x] Part 38 AppHeader
- [x] Part 39 AppShell
- [x] Part 40 FormatToolbar
- [x] Part 41 CommitGraph
- [x] Part 42 ImageCanvas
- [x] Part 43 MediaView
- [x] Part 44 MediaCompare
- [x] Part 45 ElementHost
- [x] Part 46 MarkdownView
- [x] Part 47 MarkdownPreview
- [x] Part 48 MarkdownEditor
- [x] Part 49 RichEditorHost
- [x] Part 50 CodeEditor
- [x] Part 51 DiffFrame
- [x] Part 52 DiffView
- [x] Part 53 MergeConnector
- [x] Part 54 MergeFrame
- [x] Part 55 MergeView
- [x] Part 56 TerminalScreen
- [x] Part 57 TerminalView
- [x] Part 58 Test everything

## Decisions

- D1 (2026-12-18): the owner asked that the Swift UI library never stop: one component per part, and the next
  part starts as soon as the Swift UI CI passes. Parts commit and push to `feat/GM-146-swift-ui-library`, CI on
  every part; merging still asks. Reason: the owner's instruction, and tests run only in CI.
- D2 (2026-12-18): every part runs on opus. Reason: parity and speed need judgment.
- D3 (2026-12-18): all commits use ticket GM-215. Reason: one ticket per plan avoids clashes with other branches.
- D4 (2026-12-18): no GitHub issue per part (56 would flood the tracker); README Status is the tracker, task issue
  #99. Reason: advisor's choice, the owner can ask for issues.
- D6 (2026-12-18): the owner asked for parallel worktrees. Up to three component parts run at once, each on its
  own branch and worktree with a draft PR into the integration branch; parts in one wave only, so a part never
  needs another running part's component. Parts write `results/part-NN.md`, not README, so branches do not
  conflict; the advisor merges each passing PR, ticks Status and starts the next. Reason: faster, and the
  laptop only edits (no builds, D7).
- D7 (2026-12-18): no builds or tests on the laptop; CI only. Reason: the owner's instruction.
- D5 (2026-12-18): order: simple, lists, overlays, shell, engines (CodeEditor, DiffView, MergeView, terminal
  last). A part too big for one session stops with `Part N blocked: split` and the advisor adds `Nb` parts.
  Reason: later components are built from earlier ones.
- D8 (2026-12-23): speed scenarios of untouched components flap by a few ms between runs of the same code. Only
  scenarios seen failing on the integration branch are baseline rows; any other gets one re-run. Reason: accept
  known noise without hiding a real slowdown.
- D9 (2026-12-23): no local lint, check or format run either, only code, PR and CI. Reason: the owner's instruction.
- D10 (2026-12-23): component parts do not edit `Swift-UI-Library.md` (at its word limit, and every PR conflicted
  on one line). A component's notes go in its doc comment and results file; the advisor updates the chapters.
- D11 (2026-12-23): `opus` in the Model column means Opus 5.6, started by its full id `claude-opus-5-6` (part 1 ran
  on 5.5 through the alias). Reason: the owner's instruction.
- D12 (2026-12-23): component PRs skip the Rust, app package and browser workflows and run the frontend job on Linux
  (`ci.yml`); #44 runs everything. A PR gets this once `origin/feat/GM-146-swift-ui-library` is merged into it or its
  next push. Jobs dropped with "not acquired by Runner" are re-run (`gh run rerun <run> --failed`), not fixed.
  Reason: macOS runners were the bottleneck, and the owner asked for the fastest setup.
- D13 (2026-12-24): component PRs skip the macOS Swift jobs too, and parts merge once the frontend jobs pass. Build,
  tests, match and speed run at the end, in part 58. Replaces the CI gate of D1 and D8 for parts 8 to 57. Parts 4 to
  7 merged on what had passed by then. Reason: the owner's instruction, macOS runners were the bottleneck.
- D14 (2026-12-24): one component at a time, in order, until the last. Replaces D6. Three parts move,
  since they are built from a later one: 11 SplitButton runs after 25 Menu, 49 RichEditorHost before 47, and 53
  MergeConnector before 51. Reason: the owner's instruction.
- D15 (2026-12-24): parts 8 to 57 carry one shared Code section; the session settles the design itself from the web
  component and the nearest finished twin. Reason: every part runs on Opus 5.6 and reads those files anyway.
- D16 (2026-12-24): part 58 works on `feat/GM-215-swift-test-everything`, a PR into the common branch on which the
  Swift jobs do run (`ci.yml`). #44 runs everything once, after its merge. Reason: each push to #44 would also queue
  the Rust, app package and browser jobs, and macOS runners are the bottleneck.
- D17 (2026-12-25): the speed check is paused. CI does not time the scenarios (the speed jobs are out of `ci.yml`, whose
  comment says how to bring them back), and part 58 ends with build, tests, stories and match green. The faster-than-web
  rule and `ci-baseline.md` stay as they are. Reason: the owner's decision, to go on with development.

## Handoff

- Done: part 1. Icon fix `de62e736` (`fix:[GM-215] regenerate the Swift icons after merging develop`) pushed to
  `feat/GM-146-swift-ui-library`; it fixed "Windows frontend (check + Vitest)". CI run 50159939875 on it:
  "Swift UI library (build, test)" and "Swift UI parity (match)" pass, speed 265 of 267 (fieldset-dim 39.7 vs
  33.0 ms, toolbar-top-bars 483.6 vs 438.0). "Browser version" (run 50159939830) fails on Linux x64 only, flaky
  Git menu UI tests seen on unrelated branches too. All in `ci-baseline.md`.
- Left: parts 2 to 57 (2, 3 and 4 already have branches and CI runs).
- Decisions: D1 to D7; none new.
- Files: `ci-baseline.md` (new), this README (Status, Handoff); the three icon files in
  `ui/swift/Sources/NibtreeTokens/`.
- Open questions: the two baseline speed scenarios (NFieldset, NToolbar) belong to no part; a speed pass for them
  is the advisor's call. The macOS "Rust (cargo test + clippy)" job may be cancelled for lack of a runner: re-run
  it, it passed on attempt 2. CI on this README commit is checked after this Handoff was written.
