# Part 2: The Rust side of the bridge

## Goal

`src-tauri/native`: a static library with the C interface of `bridge.md` over the `host` layer, tested from Rust. Only
additions in `src-tauri`; the desktop and browser versions behave as before.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-01.md`.
- `bridge.md`.
- `src-tauri/src/browser.rs`, `src-tauri/src/host/mod.rs`, `src-tauri/src/lib.rs` (from `run`).
- `src-tauri/cli/src/home.rs`, `src-tauri/browser/Cargo.toml`, `src-tauri/browser/src/main.rs`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `browser::prepare` picks `.nibtree-browser` through `nibtree_cli::home::use_dir_name`; the native app needs a third
  name, `.nibtree-native`.
- `Runtime::start` always makes `LaunchMode::App`; the merge tool mode (part 41) needs `LaunchMode::from_args`.
- `Bus::exit` ends the process in the browser version. Here it must reach Swift, so windows can close first.
- `Runtime::call` returns a future, so the crate needs a tokio runtime of its own.
- The release profile has `panic = "abort"`, so a panic in a command ends the app, as in the current app.
- CI (`ci.md`): C, K, F and W on every push of the draft, with R; then A and RM on macOS once ready.

## Code

Read 2026-12-25 at `b901d128`. Names are fixed; what is inside may change when the compiler says so.

- `src-tauri/Cargo.toml`: `native` joins the workspace `members`. `src-tauri/native/Cargo.toml`: package
  `nibtree-native` 0.0.0, `[lib] name = "nibtree_native"`; dependencies as `browser/Cargo.toml` writes them: `nibtree`
  without default features, `nibtree-cli`, `serde_json`, `tokio` (`rt-multi-thread`).
- `src-tauri/Cargo.lock`: CI uses `--locked` and cargo does not run here, so add the package's entry by hand, sorted by
  name after `nibtree-macros`, with only packages and versions the file already has.
- `src-tauri/cli/src/home.rs`: `pub const NATIVE_DIR_NAME: &str = ".nibtree-native";`.
- `src-tauri/src/native.rs`, `pub mod native;` in `lib.rs`. `browser.rs` has what it needs: `Runtime::call` and
  `release_tab`, `Events`, `Channels`. Give `Runtime` a second constructor that takes the `LaunchMode` and what `exit`
  does, and let `start` call it, so the browser version behaves as before and its tests stay as they are.
- `native::prepare(args)`: askpass as in `browser::prepare`; `cli` as in `lib.rs` `run`; then `use_dir_name(
  NATIVE_DIR_NAME)` and `configure_libgit2`. The folder is picked **before** `cli` runs, or that tool would look in
  `~/.nibtree`. Never call `legacy_config` here: it moves the current app's old folder.
- `src-tauri/native/src/lib.rs`: the five `extern "C"` functions, thin, with a `// Safety:` line on each `unsafe`; the
  rest in `bridge.rs`. One `OnceLock` holds the tokio runtime and `Runtime`; `context` is a pointer Swift owns, wrapped
  in a type that is `Send` and `Sync`.
- Bytes cross as pointer and length, both ways; a null pointer with length 0 is empty. JSON is UTF-8, not ended by zero.
- `nibtree_call` returns at once. Its reply comes once per `call_id`, also for bad JSON, an unknown command, a call
  before `nibtree_start` or after `nibtree_shutdown`. An error is `AppError` as JSON: `{ kind, message }`.
- A stream argument stays `"__CHANNEL__:<number>"` (`host/mod.rs`), and the number comes back in the stream callback.
- Event targets (`host::Target`) cross as a kind (all, one window, all but one) and a label.
- `Bus::exit` sends the event `exit-requested` with the code to Swift instead of ending the process.
- `nibtree_shutdown` does what `RunEvent::Exit` does in `lib.rs`: terminals, MCP, memory log; it returns the merge
  tool's exit code, or 0 in app mode.
- A panic crosses nothing: `catch_unwind` in tests and debug; release aborts, as in the current app.
- Swift side: a C target `CNibtree` in `native/Kit` (the header, a module map if needed, an empty `shim.c`), linked with
  `nibtree_native`. The search path comes from the command line (`-Xlinker -L...`), kept in one script,
  `native/scripts/core.sh`, which builds the library and prints the flags. `NibtreeKit` calls `nibtree_prepare` in one
  test, so a missing symbol fails job K.
- The header test: parse the `extern "C"` signatures and the header's, compare names, order and types.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Add `src-tauri/native` (package `nibtree-native`, `crate-type = ["staticlib", "rlib"]`) to the workspace, on
   `nibtree` without default features, as `browser` does. It must compile on Windows and Linux too, since
   `--workspace` builds it there.
3. Add `src-tauri/src/native.rs` beside `browser.rs`; share the runtime between the two instead of copying it. Add
   `NATIVE_DIR_NAME` in `cli/src/home.rs`.
4. Write the five C functions, the header `native/Kit/Sources/CNibtree/include/nibtree.h`, and a Rust test that keeps
   the two equal.
5. Make job K and job A build the library before Swift, and put the system libraries it needs (`cargo rustc -- --print
   native-static-libs` in CI) in the Swift link settings.
6. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: Rust, `src-tauri/native/src/tests.rs`: a call answers with its id; an unknown command and bad JSON answer
  with an error; events keep their order; a stream sends raw bytes; releasing a window ends its watchers; settings
  land in `.nibtree-native` only.
- Tests: The existing browser tests pass unchanged.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A path with spaces and non-ASCII
  letters in the arguments; A reply of several megabytes; Calls from several threads at once; A call after shutdown.
- Every job named under Known facts passes on the PR's last commit.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): Nothing yet.
- Do not tick README Status: the advisor does after the merge.
