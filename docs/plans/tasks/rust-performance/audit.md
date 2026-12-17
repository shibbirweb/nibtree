# rust-performance audit

The 12 items of the 2026-10-03 audit, checked on `feat/GM-214-rust-performance` at `18b91bf8` (same as
`origin/develop`, no drift) on 2026-12-18. Evidence is `path:line` on that commit; the Notes under the table hold
the extra lines and the cost reasoning, by ID. Costs come from reading the code: nothing was built or run.

| ID | Item | State | Evidence | Cost now | Do it? | Part |
|---|---|---|---|---|---|---|
| R01 | Log reloads on refs only | done | `src/lib/log/logHistory.svelte.ts:92` | none | no: done | - |
| R02 | FileView known version | done | `src/lib/views/files/fileGitInfo.ts:67` | none | no: done | - |
| R03 | Files panel refresh | partly done | `src-tauri/src/watcher.rs:567` | 1 stat per folder | no: see notes | - |
| R04 | Paths over stdin | done | `src-tauri/src/git/cli.rs:211` | none | no: done | - |
| R05 | Markdown images by scheme | done | `src/lib/views/files/previewScheme.ts:50` | none | no: done | - |
| R06 | Diff hunks from imara-diff | done | `src/lib/diff/diffViews.ts:85` | none | no: done | - |
| R07 | Change marks in Rust | done | `src-tauri/src/commands/editor.rs:66` | none | no: done | - |
| R08 | Huge status | open | `src/lib/views/changes/RepoSection.svelte:204` | ~7 MB, 50k rows | yes (L, high) | 2, 3 |
| R09 | LFS re-read on tree changes | done | `src/lib/stores/refreshPlan.ts:24` | none | no: done | - |
| R10 | Changes diff known version | done | `src-tauri/src/git/diff.rs:241` | none | no: done | - |
| R11 | One snapshot call | partly done | `src/lib/stores/repo.svelte.ts:867` | 4 calls per refs move | no: notes | - |
| R12 | Smaller items | partly done | `src/lib/log/logFilter.ts:17` | small, see notes | no: see notes | 4? |

## Notes

### R01 Log reloads on refs only (done)

- `src-tauri/src/watcher.rs:156`: `HEAD`, `packed-refs` and `refs/` count as refs; everything else in `.git` is
  index (`:170`).
- `src/lib/stores/repo.svelte.ts:949`: `historyVersion` bumps only when the branch tips change.
- `src/lib/log/logHistory.svelte.ts:92`: a reload is one `getLogPage` call with the known tips (unchanged history
  is not sent); `src-tauri/src/commands/history.rs:16` caps a page at 5000.

### R02 FileView known version (done)

- `src-tauri/src/git/files.rs:345`: `read_file` answers `unchanged` for the known version, without the text.
- `src/lib/views/files/fileEditor.svelte.ts:116`: the editor passes its known version.
- `src/lib/views/files/fileGitInfo.ts:67` and `:70`: marks rerun only when the text or the HEAD blob id changed,
  blame only when the text or the HEAD commit changed.

### R03 Files panel refresh (partly done)

- Done: `src/lib/views/files/watchExplorer.svelte.ts:57`: the reload follows `listingVersion` (structural changes)
  and the repository list, no longer `repoStore.statuses`.
- Open: `src-tauri/src/watcher.rs:567`: `workspace-changed` says only that entries changed, not where, so
  `src/lib/views/files/explorerTree.svelte.ts:168` reloads every loaded or open folder.
- Cost now: one `list_directories` call per workspace folder per structural change. Each shown folder sends its
  stamp (`explorerTree.svelte.ts:133`), so an unchanged folder costs one stat and sends nothing back.
- Do it? no: with stamps the gain is a few stats per create or delete; carrying folder lists through the
  watcher adds risk (missed folders mean stale listings) for little.

### R04 Paths over stdin (done)

- `src-tauri/src/git/cli.rs:206` to `:217`: `run_with_pathspecs` sends NUL-separated pathspecs on stdin.
- Used by Stage, Unstage and Discard: `src-tauri/src/commands/status.rs:58`, `:71`, `:93`, and the ignore command
  (`src-tauri/src/commands/ignore.rs:191`).

### R05 Markdown images by scheme (done)

- `src/lib/markdown/markdownContext.ts:35`: preview and rich editor load images through `markdownImageUrl`, which
  opens a preview scheme URL (`src/lib/views/files/previewScheme.ts:50`), registered at `src-tauri/src/lib.rs:105`.
- Data URLs remain only for images written inline in the Markdown itself (`ui/web/src/lib/markdown/links.ts:32`).

### R06 Diff hunks from imara-diff (done)

- `src-tauri/src/git/diff.rs:39`: `FileDiff.hunks` from `src-tauri/src/merge/line_diff.rs:5` (imara-diff).
- `src/lib/diff/diffViews.ts:85`: the split view overrides CodeMirror's diff with the backend hunks; the inline view
  uses them at `:47`. The fallback only runs for hunks that do not fit the texts.

### R07 Change marks in Rust (done)

- `src-tauri/src/commands/editor.rs:66`: `line_change_marks` takes the editor text as a raw body.
- `src/lib/views/files/fileGitInfo.ts:114`: the editor asks it, once per pause in typing (`:136`).
- What is left in `src/lib/editor/lineDiff.ts`: `diffLines` runs only on demand (change peek,
  `src/lib/views/files/changePeek/peekModel.ts:11`; line history, `src/lib/views/git/lineHistoryRange.ts:32`).
  `fileGitInfo.ts:9` still imports `diffLines` without using it (cleanup, not performance).

### R08 Huge status (open, GitHub #100)

- `src-tauri/src/git/status.rs:222`: `read` returns every changed file, untracked folders recursed.
- `src/lib/views/changes/RepoSection.svelte:204`: one `FileRow` per file in each group, no virtualization.
- `RepoSection.svelte:180` to `:200`: Stage all, Unstage all and Discard all send every path of the group; Rust then
  folds them into folders (`src-tauri/src/git/status.rs:206`).
- Cost now: one `FileStatus` is about 150 bytes of JSON, so 50k untracked files send about 7 MB on every status
  change (the hash at `src/lib/stores/repo.svelte.ts:902` only saves the send when nothing changed), keep 50k
  objects, draw 50k rows and send 50k paths back for a group action.
- Do it? yes (L, risk high), in two parts. The list is the safe half: `ui/web/src/lib/components/VirtualList.svelte`
  already exists. The cap is the risky half: 44 files in `src/lib` read `repoStore.statuses` (Files panel tones,
  FileView rename lookup and others) and would see only the first N files.

### R09 LFS re-read on tree changes (done)

- `src/lib/stores/refreshPlan.ts:24`: only refs, index, structure or `.gitattributes` changes bump the tree version.
- `src/lib/views/git/lfs/lfsStore.svelte.ts:50`: `follow` reads again only for a new tree version.

### R10 Changes diff known version (done)

- `src-tauri/src/git/diff.rs:241`: an unchanged diff returns None without reading the sides.
- `src/lib/views/changes/selection.svelte.ts:131`: the Changes tab passes its known version.

### R11 One snapshot call (partly done, GitHub #101)

- Done: each read already skips unchanged data. Status by hash (`src/lib/stores/repo.svelte.ts:902`), branches,
  stashes, remotes and worktrees by one fingerprint (`:933`), Log by tips, LFS by tree version.
- Done: the "twice per UI action" of #101 is gone: a write waits for the watcher and reads again only what was not
  read since (`src/lib/stores/refreshPlan.ts:60`).
- Open: no `repo_snapshot` command. A work tree edit costs one call (`get_status`); a refs change on the active
  repository costs four (`get_status`, `get_refs_snapshot`, then `get_stashes` and `list_remotes` when the
  fingerprint moved, `repo.svelte.ts:952` to `:969`), plus the Log's `get_log_page`.
- Do it? no: the calls run in parallel and send nothing when unchanged; one combined command saves two or three
  IPC round trips only on a refs change, and would merge stores that refresh on different triggers.

### R12 Smaller items (partly done)

| Item | State | Evidence | Do it? |
|---|---|---|---|
| Log filter over whole history (#102) | open | `src/lib/log/logFilter.ts:17` | no: a search feature |
| Paging huge commit file lists | open | `src-tauri/src/git/log.rs:209` | no: rare, see below |
| Raw bytes for big texts | open | `src-tauri/src/git/files.rs:60` | no: small gain |
| Resolved Node version from Rust | open | `src/lib/scripts/nodeVersion.ts:171` | no: tiny data |
| Shared test table for file names (#105) | open | issue #105 | owner: optional part 4 |
| MergeEditor keeps each side three times | partly | `src/lib/merge/mergeSession.svelte.ts:92` | no: small gain |
| Early exit in conflict marker scan | done | `src/lib/merge/model.ts:469` | no: done |
| Cached `Intl.Collator` in sidebar tree | done | `src/lib/views/sidebar/tree.ts:55` | no: done |

- Log filter: filters only the loaded commits (up to 3000 kept on reload). Searching the whole history is a new
  behavior, not a speed fix; it fits its own task under #102.
- Commit file lists: `details` sends every changed file, and for a merge each later parent's list too. Only huge
  commits (vendor imports) pay, about 60 bytes per file once per click; rename detection is capped by libgit2.
- Raw bytes: `read_file` sends up to 4 MB (`files.rs:17`) as a JSON string once per open; unchanged reloads already
  send nothing. Raw bodies would also travel as base64 in the browser app (`src/lib/browser/protocol.ts:2`).
- Node version: `list_node_versions` sends about ten installs; matching them in TypeScript costs nothing.
- File name rules: a test-only change (TypeScript `fileNames.ts` and Rust `file_ops.rs` against one table). It
  may turn up drift that needs small fixes on both sides. Not a performance item.
- MergeEditor: the session keeps the side strings in `doc` (`mergeSession.svelte.ts:244`) and CodeMirror keeps its
  own docs (`:92`, `:93`): two copies of each side on one screen while merging, a few MB at most.
- Marker scan: `hasConflictMarkers` is one regex test that stops at the first match; the editor only rescans the
  edited lines (`src/lib/editor/conflictMarkers.ts:106`).

## Proposed parts

1. Part 2, R08 list: the Changes list draws only visible rows (`VirtualList` in `RepoSection.svelte`), keeping
   keyboard selection, scroll to the selected row and group collapse. No change to the status shape. Toward #100.
2. Part 3, R08 cap: `get_status` sends counts plus the first N files per group with a `truncated` flag; Stage all,
   Unstage all and Discard all act on the whole group in Rust; every `repoStore.statuses` reader checked for the
   cap. Closes #100.
3. Part 4 (optional, owner decides), R12 file name rules: one shared test table for `fileNames.ts` and
   `file_ops.rs`, fixing the drift it finds. Closes #105.

Not proposed: R03, R11 and the rest of R12 (reasons in the Notes). #101 and #102 stay open for the owner: #101 is
mostly covered by the hashes and fingerprints, #102 is a search feature.
