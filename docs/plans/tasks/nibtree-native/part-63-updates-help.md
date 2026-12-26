# Part 63: Updates, What's New and help

## Goal

The update check for the native app's own releases, What's New, the shortcuts page and the help links.

Features finished here: `updates`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-62.md`.
- What it must do, in `docs/wiki/`: `usage/Updates.md`, `developer/How-Updates-Work.md`.
- `src/lib/update/`.
- `src/lib/help/`.
- `src/lib/views/settings/UpdatesSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `releases.ts` picks the download for this system. The current app's `.dmg` must never be offered to the native app,
  nor the other way round.
- It must stay quiet offline.
- Components it is made of: `NDialog`, `NMarkdownView`, `NBadge`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the versions, channels and the choice of a download, with a name of its own for the native app (part 69).
3. Build the dialog, What's New and the settings section.
   Also what part 61 left (D20): the settings sections "MCP server" and "Command line tool" and the dialog Help >
   Available MCP Tools, from `McpSettings.svelte`, `CliSettings.svelte`, `McpToolsDialog.svelte`, `connect.ts` and
   `toolStates.ts`, with their tests; `helpMcpTools` leaves `CommandId.waiting` then.
4. Until a native release exists, the check says so and stays quiet.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `ReleasesTests`, `UpdateTests`, `ShortcutsTests` from the web tests; a release with only the current app's
  files offers nothing.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Offline; A skipped version; A
  beta offered to a stable install.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Open What's New and each help link.
- Do not tick README Status: the advisor does after the merge.
