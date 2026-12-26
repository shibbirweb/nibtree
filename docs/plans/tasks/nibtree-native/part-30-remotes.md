# Part 30: Fetch, pull, push and sign-in prompts

## Goal

The remote actions with progress and Cancel, automatic fetch, the repository action row and menu, and the dialog for a
name, password or passphrase.

Features finished here: `remotes`, `sign-in-prompts`, `repo-actions`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-29.md`.
- What it must do, in `docs/wiki/`: `usage/Remotes.md`, `developer/How-Remotes-Work.md`, `usage/Sign-In-Prompts.md`,
  `developer/How-Sign-In-Prompts-Work.md`, `usage/Repository-Actions.md`, `developer/How-Repository-Actions-Work.md`.
- `src/lib/views/changes/repoActions.ts`, `repoMenu.ts`, `sync.ts`, `RepoActions.svelte`.
- `src/lib/stores/autoFetch.svelte.ts`, `autoFetchPlan.ts`.
- `src/lib/askpass/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Git starts the app's own program for a password; `nibtree_prepare` answers that start (part 2). It works only from a
  real bundle, not from a test program (`src-tauri/src/askpass.rs:246`).
- Commands it uses: `fetch`, `fetch_all`, `auto_fetch`, `pull`, `push`, `push_tags`, `cancel_git_command`,
  `list_remotes`, `askpass_respond`.
- Components it is made of: `NMenuButton`, `NProgressBar`, `NDialog`, `NIconButton`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the sync state, the menus and the plan for automatic fetch.
3. Build the row, the progress and Cancel.
4. Build the sign-in dialog, and check the whole way with the built app in job A.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SyncTests`, `RepoMenuTests`, `RepoPickersTests`, `AutoFetchPlanTests`, `AskpassPromptTests` from the web
  tests; push and pull against a local bare repository.
- Tests: Job A: the built app, started as git's askpass, exits with 1 when nobody answers.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No remote, no upstream, a
  rejected push; Offline, and automatic fetch stays quiet; Cancel in the middle of a fetch; Two prompts at once.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Push and pull over SSH and over HTTPS.
- Do not tick README Status: the advisor does after the merge.
