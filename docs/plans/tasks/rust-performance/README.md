# rust-performance Remaining Rust performance fixes

Finish the 2026-10-03 performance audit: find which of its 12 items are still open on `develop`, then fix the ones
worth doing, each with tests that run in CI and the docs the project requires. No new features.

The work is split into short parts. Run each part in its own new session so the context stays small.

## How to start a part

The advisor (the session in `/Users/shibbir/Personal/git-merger`) starts each part in a new session by itself,
checks it from these files and moves on until the plan is done.

To start a part by hand, start a new session in `/Users/shibbir/prefetch/git-merger/rust-perf` with one line:

```
Continue rust-performance part N from docs/plans/tasks/rust-performance/README.md.
```

The session then:

1. Reads this README (rules, formats, Status, Handoff).
2. Reads `part-NN-*.md` and only the files that part lists under "Read first".
3. Does the steps in order, writes results into the shared files, ticks the part in Status and rewrites Handoff.
4. Stops. It does not start the next part. Its last message starts with `Part N done: <one fact>` or
   `Part N blocked: <reason>`.

From split-plan-skill a part session needs only its runner checklist,
`.claude/skills/split-plan-skill/references/running-a-part.md`.

This plan runs in delivery mode: every session also follows
`.claude/skills/split-plan-skill/references/delivery-mode.md`, the section for its role.

## Base

| What | Value | Checked |
|---|---|---|
| Repository | `shibbirweb/nibtree`, worktree `/Users/shibbir/prefetch/git-merger/rust-perf` | 2026-12-18 |
| Branch | `feat/GM-214-rust-performance` from `origin/develop` at `18b91bf8`; every part starts from it | 2026-12-18 |
| Commits | `<type>:[GM-214] <summary>` (feat, fix, docs, test, chore); no Co-Authored-By | 2026-12-18 |
| Pull request | #207 (draft, into `develop`); the last part marks it ready | 2026-12-18 |
| CI | every part: push, wait for CI, fix what the part broke | 2026-12-18 |
| Issues | task #205; one sub-issue per part, numbers in the Parts table | 2026-12-18 |

Read the code from this branch only. The main folder `/Users/shibbir/Personal/git-merger` and the other worktrees
belong to other sessions: never read their working files as the base, never write there.

## Rules for every part

- Follow `CLAUDE.md` (code style, docs and changelog rules, paths, commands) and the line standard: every file at
  most 120 columns and 300 lines.
- **Never run tests, checks or the app on this laptop**: no `bun run test`, `bun run check`, `cargo test`,
  `cargo clippy`, `cargo build`, UI tests or `bun tauri dev`. They run in GitHub CI. Locally run only
  `bun run format`. If a Rust build ever runs anyway, run `cargo clean` in `src-tauri` right after it.
- Never run `cargo fmt` or `rustfmt` (it rewraps hand-styled files).
- Commit only to `feat/GM-214-rust-performance`. Never merge, never rewrite history, never force push.
- Push only to `feat/GM-214-rust-performance`, after each commit; then wait for CI with
  `gh run watch <run id> --exit-status` (run in the background) and fix what this part broke. A failure this part
  did not cause (a known flaky UI test, a lost runner) goes into Handoff, not into a fix.
- Never commit `.claude/` (the skill and local settings are untracked here on purpose).
- Never close or edit the GitHub issues; the advisor closes each part's issue after checking it.
- Every code change brings its tests (pure logic in `.ts` modules with `*.test.ts`, Rust tests with real temporary
  repositories) and its docs: a CHANGELOG line where users notice, "Bugs we fixed" for a fix, the developer
  chapter for changed behavior.
- No em-dash characters in any file.

## Shared result files

| File | Written by | What it holds |
|---|---|---|
| `audit.md` | part 1 | One row per audit item: its state on the branch, evidence, cost and whether to do it |

### `audit.md` row

| Column | Meaning |
|---|---|
| ID | R01 to R12, the audit item numbers in part 1's Known facts (stable, never reused) |
| Item | The audit item in a few words |
| State | `done`, `partly done`, `open` or `no longer applies` |
| Evidence | `path:line` on the branch that shows the state |
| Cost now | What the open part still costs (calls per refresh, bytes sent, memory), from the code |
| Do it? | `yes (S/M/L, risk low/medium/high)` or `no: <reason>` |
| Part | The proposed implementation part, filled by part 1 |

## Parts

| Part | File | Model | Issue | Output |
|---|---|---|---|---|
| 1 | `part-01-re-audit.md` | opus | #206 | `audit.md`: 12 rows and the proposed parts |

## Status

- [x] Plan drafted 2026-12-18.
- [x] Part 1 re-audit (2026-12-18): `audit.md`, 12 rows; 8 done, 3 partly done, R08 open; parts 2 to 4 proposed.

## Decisions

- D1 (2026-12-18): the owner approved commits and pushes to `feat/GM-214-rust-performance` by every part, CI on
  every part, a draft pull request into `develop` and one GitHub issue per part; merging still asks. Reason:
  delivery mode, and tests run only in CI.
- D2 (2026-12-18): every part runs on opus. Reason: performance work needs judgment; the owner keeps one model.
- D3 (2026-12-18): implementation parts are added after part 1, from `audit.md`, once the owner agrees with the
  list. Reason: most audit items already landed in October (O1 to O5), so the open work is not known yet.
- D4 (2026-12-18): all commits of this plan use ticket GM-214. Reason: one ticket per plan keeps tickets from
  clashing with other branches.

## Handoff

- Done: part 1. `audit.md` has R01 to R12 with State, `path:line` evidence (checked on `18b91bf8`, no drift from
  `origin/develop`), Cost now and Do it?. Done: R01, R02, R04, R05, R06, R07, R09, R10. Partly done: R03, R11, R12.
  Open: R08 (huge status, #100). No code changed.
- Left: the owner agrees on the "Proposed parts" in `audit.md` (D3); the advisor then adds the part files. Proposed:
  part 2 R08 virtualized Changes list, part 3 R08 status cap and whole-group actions (closes #100), part 4 optional
  R12 shared file name test table (closes #105).
- Decisions: D1 to D4; none added.
- CI on `d94840b8`: CI, macOS app, Windows installer and Linux packages passed. Browser version failed only in job
  "Linux x64", step "Git menu UI tests": `sync` timed out clicking the Stage button of `new.txt` (run 50159042455).
  Not caused by this part (two Markdown files changed; the same tests passed on the other five platforms); a flaky
  UI test.
- Files: `audit.md` (new), `README.md` (Status, Handoff).
- Open questions: (1) Agree with parts 2 and 3 for R08, list first and cap second? The cap is risky: 44 files in
  `src/lib` read `repoStore.statuses`. (2) Run part 4 (#105, test-only, not performance) or leave it? (3) #101 is
  mostly covered by hashes and fingerprints and #102 is a search feature: close, keep open, or plan separately?
  (4) `src/lib/views/files/fileGitInfo.ts:9` imports `diffLines` without using it; fold the cleanup into part 2?
