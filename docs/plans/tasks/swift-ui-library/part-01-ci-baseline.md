# Part 1: CI baseline

## Goal

The regenerated Swift icon files committed and pushed, and `ci-baseline.md` listing every check and speed
scenario that fails before any new component, so later parts can tell their own failures apart.

## Read first

- `README.md` (rules, the `ci-baseline.md` format).
- `docs/plans/swift-resume.md`, the section "Latest: CI parity (PR #44)" only.

## Known facts

- `origin/feat/GM-146-swift-ui-library` is at `88afc054`, develop merged in (checked 2026-12-18).
- CI on 88afc054: "Windows frontend (check + Vitest)" failed; the Swift icon files generated from the design
  tokens were stale after the merge (develop added folder-tree, circle-slash, split-aligned). `bun run ui:tokens`
  regenerated them; they are uncommitted in the worktree (checked 2026-12-18).
- The Swift speed job has failed on every CI run of PR #44 before the merge (Swift slower on the GitHub macOS VM
  on some scenarios); match passed (swift-resume.md, 2026-10-19).

## Code

None: this part commits the regenerated icon files and writes `ci-baseline.md`.

## Steps

1. `git status`: confirm only the three icon files are changed (besides untracked notes). Commit them as
   `fix:[GM-215] regenerate the Swift icons after merging develop` and push.
2. Wait for CI on that commit. For every failed job read the log (`gh run view <id> --log-failed`).
3. Fix a failure that comes from the merge (not speed) in this part, commit, push and wait again.
4. Write `ci-baseline.md`: one row per failing check, and one row per speed scenario that fails, with Swift and
   web times and the run id.

## Done when

- The icon commit is on `origin/feat/GM-146-swift-ui-library`.
- Every CI job on the head commit has finished; "Swift UI library (build, test)" and "Swift UI parity (match)"
  pass, and every other failure is a row in `ci-baseline.md`.

## Review before ending

- Compare two baseline speed rows with the CI log lines they came from.
- Tick this part in README Status and rewrite README Handoff.
