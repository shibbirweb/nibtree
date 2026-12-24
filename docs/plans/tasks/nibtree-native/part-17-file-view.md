# Part 17: Opening, editing and saving files

## Goal

A file opens in `NCodeEditor`, is edited, saved by hand or on its own, follows changes on disk, and unsaved text
survives a restart. New File makes an untitled tab.

Features finished here: `editor`, `new-file-and-unsaved-changes`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-16.md`.
- What it must do, in `docs/wiki/`: `usage/Editor-and-Tabs.md`, `developer/How-the-Editor-Works.md`,
  `usage/New-File-and-Unsaved-Changes.md`, `developer/How-New-Files-and-Unsaved-Changes-Work.md`.
- `src/lib/views/files/FileView.svelte`, `fileEditor.svelte.ts`, `fileSave.svelte.ts`, `watchFile.svelte.ts`,
  `saveQueue.ts`, `UntitledView.svelte`.
- `src/lib/editor/autoSave.ts`, `saveCleanup.ts`, `reloadChange.ts`.
- `src/lib/stores/unsavedText.svelte.ts`, `untitledTabs.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NCodeEditor` always gives text back with "\n"; the file's own line ends must be kept by the store.
- `write_worktree_file` takes a raw body: one line of JSON, then the text.
- Commands it uses: `read_worktree_file`, `write_worktree_file`, `watch_open_files`, `unsaved_write`, `unsaved_read`,
  `unsaved_remove`, `unsaved_list`.
- Components it is made of: `NCodeEditor`, `NNotice`, `NEmptyState`, `NBreadcrumbs`, `NToolbar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the save rules: queue, clean up on save, auto save, encoding and line ends.
3. Build the file view and the untitled view, with the reload notice.
4. Port hot exit: unsaved text kept, listed and restored.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `AutoSaveTests`, `SaveCleanupTests`, `ReloadChangeTests`, `SaveQueueTests`, `UntitledTabsTests`,
  `FileToolbarTests` from the web tests.
- Tests: On the messy demo: a file with Windows line ends and no last line break stays that way; a write outside while
  there are edits asks.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Binary, empty, 1 MB and
  4000-line files; A file without write permission; A file deleted while it is open; Quit during a save.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Edit, quit without saving, start again.
- Do not tick README Status: the advisor does after the merge.
