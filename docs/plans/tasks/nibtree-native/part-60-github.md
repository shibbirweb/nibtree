# Part 60: GitHub

## Goal

Sign in, share a project, create a gist, sync a fork, and links to GitHub.

Features finished here: `github`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-59.md`.
- What it must do, in `docs/wiki/`: `usage/GitHub.md`, `developer/How-GitHub-Works.md`.
- `src/lib/views/github/`, `src/lib/views/git/github.ts`.
- `src/lib/views/settings/GitHubSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The token is in the macOS keychain under one name for both apps (`src-tauri/src/github/secrets.rs:8`). An app signed
  "ad hoc" changes with every build, so macOS may ask for the keychain password each time. README Decision D14.
- Commands it uses: `github_account`, `github_cli_status`, `github_sign_in_with_token`, `github_sign_in_with_cli`,
  `github_sign_out`, `github_share_project`, `github_repository`, `github_sync_fork`, `github_create_gist`.
- Components it is made of: `NDialog`, `NAvatar`, `NField`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the model.
3. Build the sign-in, the dialogs and the settings section.
4. No test talks to GitHub or to the real keychain.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `GitHubModelTests`, `GitHubLinksTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A token without the needed
  rights; Offline; A name that is taken.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Sign in, share a test project, delete it on GitHub.
- Do not tick README Status: the advisor does after the merge.
