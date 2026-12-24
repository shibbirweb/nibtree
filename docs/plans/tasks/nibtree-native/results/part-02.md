# Part 2 results: the Rust side of the bridge

## Check list

"Rust test" means `src-tauri/native/src/tests*`, run on Linux and Windows. Nobody sees this part, so there is no screen
to try. The messy demo does not exist before part 3: the tests made their own folders with difficult names instead.

- [x] A call answers with its id, and two calls do not mix: Rust test.
- [x] An unknown command, a missing argument, bad JSON and bytes that are not UTF-8 answer with an error: Rust test.
- [x] Events keep their order: Rust test, 40 setting changes one after the other.
- [x] A JSON stream comes with its number and before the reply: Rust test, Find in Files.
- [x] A stream sends raw bytes, and keys typed without waiting stay in order: Rust test with a real shell, Linux only.
- [ ] A terminal through the bridge on Windows: not checked, the test needs a POSIX shell. The app is for macOS.
- [x] Releasing a window ends its watchers: Rust test, a change is reported before and not after.
- [ ] Releasing a window ends its terminals and searches: not checked here; it is the call the browser version uses.
- [x] Settings land in `.nibtree-native` only: Rust test, no `.nibtree` or `.nibtree-browser` appears.
- [x] A path with spaces and non-ASCII letters in the arguments: Rust test, `wörk space 日本 🌳/naïve 文件 🌱.txt`.
- [x] A reply of several megabytes: Rust test, 4 MB of text, sent and read back equal.
- [x] Calls from several threads at once: Rust test, 8 threads with 50 calls each, one answer for each.
- [x] A call before the start and one after shutdown: Rust test through the C functions.
- [x] The merge tool's Save and Cancel ask Swift to end and give codes 0 and 1: Rust test.
- [x] Swift links the library and calls it: `CoreTests` in job K, on Linux.
- [ ] A start by git for a password, and `cli`: not checked through the C function. `main.swift` does not call it yet.
- [ ] Everything on macOS: not checked, see Left.

## Done

- `src-tauri/native`: the five C functions, the callbacks, and the calls on a tokio runtime of its own.
- `src-tauri/src/native.rs`: settings folder, launch modes, `exit-requested`, shutdown. `browser.rs` got a second
  constructor, `Runtime::launch`; its tests are unchanged and pass.
- `native/Kit`: the C target `CNibtree` with `nibtree.h`, and `Core.prepare()`. A Rust test compares names, order and
  types of the header with the Rust side.
- `native/scripts/core.sh` builds the library and prints the flags. Jobs K and A, and `build-app.sh`, use it.
- Job RM (Rust on macOS) was in `ci.md` but not in `native.yml`. It is now.

## Left

Only macOS can prove these, and no macOS job had run when this was written:

- Job A: the app links the core. The macOS frameworks in `native/Kit/Package.swift` were chosen by reading the
  dependencies, not from a macOS build. If linking fails, copy the list from the line `native-static-libs` in the step
  "Build the Rust core".
- Job A: the size of the app with the core in it, and the release build (`core.sh --release`).
- Job RM: the Rust tests, among them the terminal one with zsh and the watcher one.

For part 3: `main.swift` should call `Core.prepare()` first and end with its code, before git can ask for a password.

## Decisions

- Bytes cross as one small struct, `nibtree_bytes { data, length }`, instead of two parameters each time. Reason: a call
  would have nine parameters, more than clippy allows.
- Calls start one after the other, and each runs up to its first wait before the next starts. Reason: with a task for
  each call, two keys sent to a terminal could change places.
- A call before `nibtree_start` is answered with an error once the core starts. Reason: before that there is no callback.
- After `nibtree_shutdown` no event or stream message starts, but commands that still run may reply, so the context
  pointer must live until the process ends.
- `nibtree_start` picks the settings folder again, so a program that skips `nibtree_prepare` never uses `~/.nibtree`.

## Files

`src-tauri/native/`, `src-tauri/src/native.rs`, `browser.rs` and `lib.rs`, `src-tauri/cli/src/home.rs`,
`src-tauri/Cargo.toml` and `Cargo.lock`, `native/Kit/Package.swift`, `native/Kit/Sources/CNibtree/`, `Core.swift` with
its test, `native/scripts/core.sh` and `build-app.sh`, `.github/workflows/native.yml`, `bridge.md`, `ci.md`.

`features.md` and `library-gaps.md` do not change: this part has no feature and no component.

## Open questions

- The browser version starts a task for each call, so keys typed in its terminal could change places. Nobody reported
  it. Fix it there too? Recommended: yes, in a pull request of its own into `develop`.

## By hand

Nothing yet.

## CI runs

| Run | Commit | Job | Result | Time |
|---|---|---|---|---|
| 51677730675 | `f3d10353`, draft | K | failed: `mcp::cli` is missing without `desktop` | 1 min 38 s |
| 51677730675 | `f3d10353`, draft | R Linux | passed | 5 min 49 s |
| 51677730675 | `f3d10353`, draft | R Windows | failed: a test path that is not absolute there | 9 min 28 s |
| 51679257509 | `99b0007e`, draft | K | passed, 4 Swift tests | 2 min 38 s |
| 51679257509 | `99b0007e`, draft | R Linux | passed, 17 bridge tests | 12 min 56 s |
| 51679257509 | `99b0007e`, draft | R Windows | passed, 16 bridge tests | 12 min 15 s |
| 51679257641 | `99b0007e`, draft | F | passed | 1 min 21 s |
| 51679257641 | `99b0007e`, draft | W | passed | 1 min 24 s |

The last commit adds this file and `-lz` to the Swift link settings, as rustc lists it. Its runs are on the pull request
(#273).
