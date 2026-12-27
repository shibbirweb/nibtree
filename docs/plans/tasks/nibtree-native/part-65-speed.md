# Part 65: Speed

## Goal

Times for what a person waits for, in the native app and in the current one, and the slow ones fixed.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-64.md`.
- `docs/wiki/developer/Swift-UI-Speed.md`, `Swift-UI-Bench.md`.
- `src/lib/mcp/perf.ts`, `src-tauri/src/mcp/tools/performance.rs` (what the current app can already time).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The library's timing against the web is paused (D9). This part times the app, not components.
- GitHub's runners differ from run to run, so both apps are timed in the same job, several times in turn. The owner's
  Mac is the real answer: the app prints the same table with `--measure`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Write `NibtreeNative --measure <folder>`: start to first window, open the messy demo, open a 4000-line file, type
   100 letters, scroll it, open a large diff, 10,000 commits in the log, Go to File, 50 MB of terminal output.
3. Time the same in the current app, and write both in `measurements.md`.
4. Fix each step that is not faster, the slowest first; time the bridge's large replies, and give a slow one raw bytes
   (`bridge.md`). Clean stop point: after the table is written.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.
6. Add the MCP tools `get_ui_performance` and `scroll_view` (`McpTools` in `native/Kit`, `src/lib/mcp/`), and take
   them out of `later` in `ToolDefsTests`.

## Done when

- Tests: The measuring steps run in CI as a test that they finish; the numbers are a report, not a gate.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The first start after a restart
  of the Mac; A repository on a slow disk.
- Every job named under Known facts passes on the PR's last commit.
- `measurements.md` has a row for each measure, both apps, with the run it came from.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): Run `--measure` on your own Mac.
- Do not tick README Status: the advisor does after the merge.
