# Part 29: Commit box

## Goal

The message, amend, commit and its variants, options, author, templates, drafts per repository, and both layouts.

Features finished here: `changes`, `commit-options`, `commit-box-layout`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-28.md`.
- What it must do, in `docs/wiki/`: `usage/Changes-and-Commits.md`, `developer/How-Changes-and-Commits-Work.md`,
  `usage/Commit-Options.md`, `developer/How-Commit-Options-Work.md`, `usage/Commit-Box-Layout.md`,
  `developer/How-the-Commit-Box-Layout-Works.md`.
- `src/lib/views/changes/CommitBox.svelte`, `CommitMessageField.svelte`, `CommitOptionsPopover.svelte`,
  `IdentityDialog.svelte`, `commitMessages.ts`, `commitTemplates.ts`, `commitOptions.ts`, `drafts.ts`,
  `layout.svelte.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `commit`, `commit_all`, `commit_files`, `undo_last_commit`, `get_head_message`, `get_identity`,
  `set_identity`, `recent_commit_messages`, `get_commit_template`.
- Components it is made of: `NTextArea`, `NSplitButton`, `NPopover`, `NDialog`, `NSelect`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the message rules, options, templates and drafts.
3. Build the box in both layouts.
4. Show a failed hook's output in full. Add the scenes `commit-box` and `commit-box-per-repo`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `CommitMessagesTests`, `CommitMessageMenusTests`, `CommitOptionsTests`, `CommitTemplatesTests`,
  `CommitFieldsTests`, `DraftsTests`, `IdentityTests` from the web tests; a commit, an amend and an undo on the messy
  demo.
- Edge cases tried on the messy demo, each marked checked or not in the results file: The first commit of a
  repository; No identity set; A hook that fails with 200 lines; A commit during a merge; An empty message.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Commit, amend, undo in a test repository.
- Do not tick README Status: the advisor does after the merge.
