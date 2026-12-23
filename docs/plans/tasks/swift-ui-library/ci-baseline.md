# CI baseline for swift-ui-library

Checks and speed scenarios that fail on the integration branch before any new component, read from CI on
`de62e736` (the icon fix on top of `5d24a59a`). A later part's failure that is a row here is not that part's to
fix; anything else is.

Run `50159939875` is the "CI" workflow; `50159939830` is "Browser version". Speed times are Swift / web in ms,
as the speed job prints them in its `::notice` annotations (`gh api repos/shibbirweb/nibtree/check-runs/<job
id>/annotations`).

| Check | Result | Run | Note |
|---|---|---|---|
| Swift UI parity (speed) | Failed: 265 of 267 pass, the 2 below fail | 50159939875 | Job 154679827214 |
| fieldset-dim | Swift 39.7 / web 33.0 | 50159939875 | NFieldset, existing; no part touches it |
| toolbar-top-bars | Swift 483.6 / web 438.0 | 50159939875 | NToolbar, existing; no part touches it |
| toolbar-boxed-bars | Swift 649.7 / web 600.0 | 50195292555 | NToolbar; `5803fc23`, no component merged yet |
| zoom-bar-actual | Swift 88.6 / web 76.0 | 50195292555 | NZoomBar; `5803fc23`, no component merged yet |
| Browser version: Linux x64 | Git menu UI tests flaky (see below) | 50159939830 | Not Swift; fails elsewhere too |

## Browser version: Linux x64

The "Git menu UI tests" step fails on Linux x64 only, a different test each time, on branches that change no app
code: attempt 1 `history` (Open button timeout) and `features: Changes panel: Cmd+Enter ... commits`; attempt 2
`history` only. Runs 50187240364, 50172988199, 50169116898 (GM-214, not Swift) and 50161739004 fail on `sync`
(Stage button timeout) and the same Cmd+Enter test; 50189320820 and 50180027628 pass. The other five platforms
pass. A part that changes only `ui/swift` and its plan files may ignore it.

## Passed on the same commit

Swift UI library (build, test), Swift UI parity (match), Frontend (check + Vitest), Windows frontend (check +
Vitest), Linux Rust, Windows Rust, and the macOS app, Windows installer and Linux packages workflows.
"Rust (cargo test + clippy)" (macOS) was cancelled in attempt 1 (no runner took it, macOS arm64 capacity) and
passed in attempt 2. A part that sees that cancel should re-run the job, not fix code.
