# Part 3: The Swift client and the messy demo

## Goal

`CoreClient` in `NibtreeKit`: async calls, events and streams with typed replies, checked against the real core. Also
the messy demo every later part tests on.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-02.md`.
- `bridge.md`, `results/part-02.md`.
- `src/lib/api.ts` and `src/lib/types.ts` (the parts the first commands need).
- `scripts/make-workspace-demo.sh`, `scripts/make-conflict-repo.sh`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `src/lib/types.ts` (1454 lines) mirrors the Rust types; the Swift types are written part by part, only when a
  command is used.
- `make-workspace-demo.sh` has a nested repository and one in a merge, but short names and few files.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Write `CoreClient` (`call`, `stream`, `events(for:)`), `CoreError` (`kind`, `message`) and the raw-body form
   (`src/lib/rawBody.ts`: one line of JSON, then the bytes).
3. Write `native/scripts/make-messy-demo.sh <dir>` on top of the two scripts: nested repositories with plain folders
   between them, the active one not first; names over 80 characters, paths over 10 levels, é, ü, CJK, emoji, spaces,
   dots and brackets; 3000 files in one repository, a 4000-line and a 1 MB file, empty, binary, image and PDF files;
   one repository in a conflicted merge, one with no commits, one with a detached HEAD, a submodule, renamed and
   deleted files. It refuses a folder that is not empty.
4. Type the first commands: `open_workspace`, `discover_repositories`, `get_status`, `get_refs`, `load_config`,
   `update_config`, `watch_workspace`.
5. Add `ReplyCheck`, the test helper every later part uses: it runs a command on the messy demo, decodes the reply,
   and fails on a field Swift does not know.
6. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: `CoreClientTests`: a reply, an error, two calls at once, an event for this window and not for another, a
  stream in order, a client that goes away with calls open.
- Tests: `ReplyTests`: every typed command decodes on the messy demo, on Linux and macOS.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Status of a repository with no
  commits; A folder with no repository; A file changed while it is read.
- Every job named under Known facts passes on the PR's last commit.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): Nothing yet.
- Do not tick README Status: the advisor does after the merge.
