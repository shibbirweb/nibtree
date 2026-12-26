# Part 69: Packaging, docs and the final check

## Goal

An app a person can install: both processor kinds, an icon, a disk image, the release workflow, and the wiki pages.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-68.md`.
- `.github/workflows/release.yml` and `macos-app.yml`.
- `docs/wiki/developer/Releases-and-CI.md`, `Platforms-and-Signing.md`.
- The owner's answers in README Decisions (name, signing, channel).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The current app is universal and not signed or notarized (GitHub issue #71).
- `release.yml` publishes from `master`; `releases.ts` picks a download by file name, so the native file needs a name
  the current app never picks.
- CI (`ci.md`): C, K, F and W on every push of the draft, with R; then A and L (the library changes) and P (label
  `native-pictures`) and RM on macOS once ready; after the merge, everything (milestone 8).

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Build for both processor kinds, with the icon, the version from `src-tauri/Cargo.toml`, and a disk image.
3. Add the native app to the release workflow behind a switch that is off until the owner turns it on.
4. Write the user page and finish the developer chapters; list the features and the known differences.
5. Run everything once more, write the pull request's description, and leave the last merge into `develop` to the
   owner's word.
6. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: The disk image opens, both processor kinds are in the program, and `cli status` answers, as `macos-app.yml`
  checks for the current app.
- Tests: The current app's update check offers nothing native, and the other way round.
- Edge cases tried on the messy demo, each marked checked or not in the results file: An older macOS than 14 says so
  instead of crashing; Installing over a copy that runs.
- Every job named under Known facts passes on the PR's last commit.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 8.
- Do not tick README Status: the advisor does after the merge.
