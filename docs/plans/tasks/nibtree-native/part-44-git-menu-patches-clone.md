# Part 44: Clone, remotes and patches

## Goal

Clone with its progress, the Remotes dialog, and patches made and applied from files, commits and the clipboard.

Features finished here: `git-dialogs`.

Features begun or continued, not finished: `git-menu` (until part 45).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-43.md`.
- What it must do, in `docs/wiki/`: `usage/Git-Dialogs.md`, `developer/How-the-Git-Dialogs-Work.md`,
  `usage/Git-Menu.md`, `developer/How-the-Git-Menu-Works.md`.
- `src/lib/views/git/CloneDialog.svelte`, `RemotesDialog.svelte`, `gitMenuActions.ts`, `gitMenuInputs.ts`,
  `remoteLinks.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `clone_repository`, `add_remote`, `edit_remote`, `remove_remote`, `create_patch`,
  `create_commit_patch`, `apply_patch`, `read_clipboard_text`.
- Components it is made of: `NDialog`, `NProgressBar`, `NDataTable`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the links and the inputs.
3. Build Clone (from the welcome screen too), Remotes, Create Patch and Apply Patch.
4. Switch on their menu items.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `RemoteLinksTests` from the web tests; clone a local repository, stop a clone, make a patch and apply it.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Clone into a folder that is not
  empty; A patch that does not apply; A patch with binary files; A remote address with a password in it is never
  shown.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Clone a repository from GitHub.
- Do not tick README Status: the advisor does after the merge.
