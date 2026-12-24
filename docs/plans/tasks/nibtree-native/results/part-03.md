# Part 3 results: the Swift client and the messy demo

## Check list

"Fake" means a test against a core the test plays itself (`CoreClientTests`), "real" one against the Rust core
(`RealCoreTests`), "demo" one against the Rust core on the messy demo (`ReplyTests`). All ran in job K, on Linux only.
Nobody sees this part, so there is no screen to try.

- [x] A command gives its typed reply, and an error with its kind and message: fake and real.
- [x] An error kind, or another word, that Swift does not know is kept and fails nothing: fake.
- [x] A reply Swift cannot read names the command: fake.
- [x] Calls at once keep their own replies: fake with two answered in the other order, real with 40.
- [x] An event for all windows, for one, and for all but one reaches exactly those: fake, and `config-changed` real.
- [x] A stream keeps its order and ends with the reply: fake with 501 messages, real with Find in Files.
- [x] A terminal's stream stays open after the reply: fake only, no real terminal was started from Swift.
- [x] Cancelling a task throws at once and drops the late reply: fake.
- [x] Shutdown, and a client that goes away, with calls and streams open: fake.
- [ ] Shutdown of the real core from Swift: not checked, all tests share the one core of the process.
- [x] An editor's text with CRLF, quotes and non-ASCII letters goes as raw bytes and comes back: real.
- [x] Every typed command decodes on the messy demo without a field Swift lacks: demo, all 11 repositories.
- [x] Status of a repository with no commits: demo.
- [x] A folder with no repository: real and demo. Also a folder that is missing, and a file instead of a folder: real.
- [x] A file changed while it is read: real, 50 statuses while a staged file is written again and again.
- [x] Detached HEAD, conflicts, renamed, deleted, a file that became a link, a submodule with changes, ahead and
  behind, names with é, ü, CJK, emoji, spaces, dots and brackets: demo.
- [x] A watched folder reports a change to its window only: real.
- [x] Settings land in the test's own home: real.
- [ ] Everything on macOS: not checked, see Left.
- [ ] The app started by git for a password, or as `cli`: not checked, `main.swift` only compiles on macOS.
- [ ] The image and the PDF of the demo opened by a viewer: not checked, nobody looked at them.

## Done

- `native/Kit/Sources/NibtreeKit/Core/`: `CoreClient`, `RustCore`, `CoreTransport`, `CoreInbox`, `CoreError`, `RawBody`,
  `JSONValue`, `CoreArguments`, `CoreWord`. `Types/` and `Commands/` with the seven commands and their three events.
- `ReplyCheck` in the test target, with tests that it does find a missing field.
- `native/scripts/make-messy-demo.sh`, 4 seconds on Linux. Its head lists what is in it.
- `main.swift` calls `Core.prepare()` first and ends with its code.
- Jobs K and A make the demo. Job A also builds and tests the kit, which it did not do before.

## Left

Only macOS can prove these:

- Job A links the core into the app. Part 2's job A was cancelled, so its list of frameworks in
  `native/Kit/Package.swift` has still never been linked. Part 2's Rust job on macOS did pass (run 51683345793).
- The kit compiles without a warning with macOS's Swift (6.3.3 in part 1, Linux has 6.4.3), and its tests pass there.
- `make-messy-demo.sh` with the macOS `sh`, `awk` and `git`, and difficult names on APFS.
- `main.swift` compiles with `Core.prepare()`, and `--check` still answers `ok`.

## Decisions

- A command takes `CoreArguments`, written `["repoPath": repoPath, "knownHash": nil]`, and not any `Encodable` struct. A
  value in it may be a struct. Reason: every command takes an object, and a stream adds its channel to it.
- `ReplyCheck` also fails on a field that is null in every reply, because a nil that Swift leaves out looks the same as a
  field Swift lacks. Only `status.bisect` is left out: no repository of the demo is in a bisect.
- Cancelling throws `CancellationError` at once, even when the command then succeeds in Rust. After a cancelled write, a
  screen must read the state again.
- Numbers in `JSONValue` are doubles, as in the current app.
- The repository to work in is `projekte & ünïcode/atlas – 日本語 🌳 [v2.0]`, the sixth of eleven.

## For later parts

- Two calls made from separate tasks may start in any order. Part 49 (terminal keys) must send them from one task, or add
  a call that does not wait.
- `shutdown()` may take seconds and blocks its thread, so part 7 should not leave a window frozen meanwhile.
- `exit-requested` is an event for all windows: something must listen before the merge tool is used (part 41).

## Files

`native/Kit/Sources/NibtreeKit/` (`Core/`, `Types/`, `Commands/`), `native/Kit/Tests/NibtreeKitTests/`,
`native/scripts/make-messy-demo.sh`, `native/App/Sources/NibtreeNative/main.swift`, `.github/workflows/native.yml`,
`bridge.md`, `ci.md`. `features.md` and `library-gaps.md` do not change: this part has no feature and no component.

## Open questions

None.

## By hand

Nothing yet.

## CI runs

| Run | Commit | Job | Result | Time |
|---|---|---|---|---|
| 51685663034 | `c1aca1bc`, draft | K | passed, 42 Swift tests, none skipped | 2 min 26 s |
| 51685663180 | `c1aca1bc`, draft | F | passed | 1 min 6 s |
| 51685663180 | `c1aca1bc`, draft | W | passed | 1 min 10 s |

The last commit adds only this file, `bridge.md` and `ci.md`. Its runs are on the pull request (#274).
