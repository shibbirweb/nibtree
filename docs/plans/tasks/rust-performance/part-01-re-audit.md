# Part 1: re-audit

## Goal

`audit.md`: for each of the 12 items of the 2026-10-03 audit, whether it is still open on this branch, what it
still costs and whether to do it, plus a proposed list of implementation parts. No code changes; fixes come in
later parts, added once the owner agrees.

## Read first

- `README.md` (rules, base, the `audit.md` row format).
- Only the source files your searches point at, by line range.

## Known facts

The 12 audit items (from the owner's notes, 2026-10-03). Most of O1 to O5 of the October basics plan landed in
`develop` after that, so many may be done.

- R01 Log: the watcher tells refs changes from index writes (`watcher.rs`), `historyVersion` bumps only on refs,
  and a reload is one `get_log` call (raise `MAX_PAGE`). Stops Log reloads of up to 10 history walks per stage.
- R02 FileView: `read_worktree_file` returns a version and takes `knownVersion`; blame and change marks rerun
  only when the text or the HEAD blob oid changed.
- R03 Files panel: the refresh effect in `FileExplorer.svelte` should not depend on `repoStore.statuses`; later,
  `workspace-changed` carries the changed folders.
- R04 Stage, Unstage, Discard pass paths over stdin (`--pathspec-from-file=- --pathspec-file-nul`).
- R05 Markdown preview and rich editor: local images through the preview scheme, not base64 data URLs.
- R06 Diffs: `FileDiff` carries imara-diff hunks; DiffView stops collapsing ordinary diffs into one change.
- R07 Change marks: a `line_change_marks` command in Rust; `lineDiff.ts` keeps only the needed window.
- R08 Huge status: counts plus the first N per group, truncated flag; group actions; a virtualized Changes list
  (`RepoSection.svelte`). GitHub issue #100.
- R09 LFS: re-read only on refs or index changes, not on every status refresh.
- R10 Changes diff: `FileDiff` version plus `knownVersion`, so an unchanged diff is not sent again.
- R11 `repo_snapshot(repoPath, known hashes)`: one call returning only the changed parts instead of 5 or 6 reads
  per refresh. GitHub issue #101.
- R12 Smaller: Log filter over the whole history (issue #102); paging huge commit file lists; raw bytes for big
  texts; resolved Node version from Rust; one shared test table for file name rules (issue #105); MergeEditor
  keeps each side three times; early exit in the conflict marker scan; a cached `Intl.Collator` in the sidebar
  tree.
- Quick searches on `origin/develop` (advisor, 2026-12-18): `pathspec-from-file` found in `src-tauri/src` (R04),
  `imara` in `Cargo.toml` and source (R06), `line_change_marks` (R07), `known_version` in 8 files (R02),
  `truncated` in status code (R08); `repo_snapshot` not found (R11). Confirm each with `path:line`.

## Code

None: this part reads code and writes only `audit.md`.

## Steps

1. For each item R01 to R12, search the branch (`git grep -n <name> -- src src-tauri/src ui/web/src`) and read only
   the lines that show whether it landed. Fill State and Evidence.
2. For every item that is `open` or `partly done`, work out from the code what it still costs: how many backend
   calls one refresh or one save makes, what data is sent again unchanged, what is kept in memory. No builds, no
   tests, no running the app. Fill Cost now.
3. Decide Do it? for each: size S, M or L for one session each, and the risk. Say `no` with a reason when the gain
   is small or the item no longer applies.
4. Under the table in `audit.md`, write "Proposed parts": one line per implementation part in the order to run
   them, each with its R ids, a one-line output, and the GitHub issue it would close if one exists (#100, #101,
   #102, #105). Keep each part to one session. Clean stop point: after the table is complete.
5. Commit `audit.md` and the README changes as `docs:[GM-214] re-audit the remaining Rust performance items`,
   push, and wait for CI.

## Done when

- `audit.md` has 12 rows, R01 to R12, each with a State and `path:line` evidence.
- Every `open` or `partly done` row has Cost now and Do it? filled.
- "Proposed parts" lists the implementation parts with their R ids.
- The commit is pushed to `feat/GM-214-rust-performance` and its CI run is finished (failures it did not cause
  are named in Handoff).

## Review before ending

- Re-open three `done` rows' evidence and confirm the quoted line says what the row claims.
- Tick this part in README Status and rewrite README Handoff (Open questions: anything the owner must decide
  about the proposed parts).
