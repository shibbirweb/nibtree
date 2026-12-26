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

Read 2026-12-25 at part 2's end. Names are fixed; what is inside may change when the compiler says so.

- First, `native/App/Sources/NibtreeNative/main.swift`: `Core.prepare()` before anything else, and end with its code.
- `native/Kit/Sources/NibtreeKit/Core/`: one file each, no SwiftUI or AppKit, Foundation as Linux has it.
- `CoreError`: `Error, Decodable, Equatable`; `kind` (`git`, `io`, `command`, `invalid`, or any other text kept as it
  is) and `message`.
- `CoreTransport`, a `Sendable` protocol: start, call, release a window, shut down. `RustCore` is the real one over
  `nibtree.h`, one for the process, since the core starts once; tests of the client's own rules use a fake one.
- `RustCore`: the context is `Unmanaged.passRetained` of a class that lives to the end of the process. The three
  `@convention(c)` callbacks copy the bytes to `Data` at once. No Swift lock is held while calling into Rust.
- `CoreClient` (`final class`, `Sendable`): `call<Reply: Decodable & Sendable>(_ command:, _ arguments:, window:)
  async throws -> Reply`, one form for `void` commands (the reply is JSON `null`), `callRaw` with an editor's text,
  `events(for: windowLabel) -> AsyncStream<CoreEvent>`, `stream(...)`. Open calls are kept by `call_id` in a
  `Mutex`-like box that Linux has too (`NSLock` in one small type); each continuation is resumed exactly once, also
  after shutdown.
- Order: events and stream messages go into their `AsyncStream` from the callback itself, never through a new `Task`,
  which could change their order. A call's stream ends when its reply arrives, unless the command keeps it (terminal).
- An event for all windows, for one, or for all but one reaches exactly the windows `nibtree.h` says.
- Cancelling the Swift task does not stop the Rust command; say so in the doc comment and drop the reply.
- Arguments are `Encodable` structs or a small `CoreArguments` JSON value; keys are camelCase as in `api.ts`. `Data` is
  decoded with one shared way of making a `JSONDecoder`, off the main actor.
- `RawBody`: the arguments as one line of JSON, a newline, then the UTF-8 text, as `rawBody.ts`, with its tests.
- Types in `native/Kit/Sources/NibtreeKit/Types/`, named as in `types.ts`, `Sendable` and `Equatable`. A set of words
  that may grow is an enum with an `unknown(String)` case, never a decoding failure.
- Commands as typed functions in extensions by area (`CoreClient+Workspace.swift`, `+Status`, `+Refs`, `+Config`), so
  screens never write a command name.
- `ReplyCheck` in the test target: decodes the reply, encodes the Swift value again and compares keys with the raw JSON,
  so a field Swift lacks fails the test with its path. A field left out on purpose is listed with its reason.
- `native/scripts/make-messy-demo.sh`: plain `sh`, for macOS and Linux, its own git identity and config, and fast: many
  files in one loop and one commit. Job K makes it once and passes its folder in `NIBTREE_MESSY_DEMO`; without the
  variable those tests are skipped with a message, and job K fails if they were skipped.
- Tests set `HOME` to a temporary folder before the core starts, in job K and in job A.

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
