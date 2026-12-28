# Part 28: Changes list

## Goal

Changed files by repository and section, selected and staged, unstaged, discarded, ignored, with the menus. Replaces
the read-only list of part 4.

Features finished here: `gitignore`.

Features begun or continued, not finished: `changes` (until part 29).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-27.md`.
- What it must do, in `docs/wiki/`: `usage/Changes-and-Commits.md`, `developer/How-Changes-and-Commits-Work.md`,
  `usage/Ignoring-Files.md`, `developer/How-Ignoring-Files-Works.md`.
- `src/lib/views/ChangesView.svelte`, `src/lib/views/changes/RepoSection.svelte`, `sections.ts`,
  `selection.svelte.ts`, `mutations.ts`, `fileStatus.ts`.
- `src/lib/ignore/`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `stage_files`, `unstage_files`, `discard_files`, `restore_discarded_lines`, `add_to_ignore`,
  `ensure_ignore_file`, `untrack_files`.
- Components it is made of: `NListRegion`, `NFileRow`, `NTree`, `NMenu`, `NStatusLetter`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

Read 2026-12-28, while part 26 was tested. **Order**: the actions as rules and a store (1), the list (2), the menus (3),
ignoring (4), what else opens it (5). After 2 is a clean stop: if the session is over half full there, end with
everything pushed and name what is left.

**Two things the plan names are not in the current app**: a tree in this list, and Undo after files are discarded. Do
not build them. `restore_discarded_lines` is Undo for discarded lines and belongs to part 32. "Selecting over two
repositories" is one selected row that the arrows move from one repository into the next, not several rows.

**0. First, in the core: names are not patterns.** Read in the code, not tried: `cli::run_with_pathspecs` gives names to
git as pathspecs without `--literal-pathspecs` (only `ignore.rs` has it). So Discard of `[id].ts` would restore `i.ts`
and `d.ts` too, `a*.txt` would take `ab.txt`, and a name that begins with `:` fails. The current app has the same core.

- Prove it with Rust tests that fail first: stage, unstage and discard of `[id].ts` beside a changed `i.ts`, of
  `a*.txt` beside `ab.txt`, and of `:x.txt`, each in a repository of `TestRepo`. A folder folded by `fold_pathspecs`
  must still take all in it.
- Then `--literal-pathspecs` before the subcommand, in that one function. Look at all its callers, and at every other
  place that hands names to git (`git add`, `restore`, `rm`, `checkout`, `stash`, `log --`).
- A line in `CHANGELOG.md` and one in "Bugs we fixed" of `How-Changes-and-Commits-Work.md`, as it is a repair of the
  current app too. If the tests do not fail, write that here instead and change nothing.

**1. The actions**: `mutations.ts` and the path lists of `fileStatus.ts`. Part 4 has `ChangesStore`, `ChangeSelection`,
`ChangeRow` and `ChangeSections`; extend them. Run each through `WorkspaceStore+Running` for the repository of the row,
never for the active one, and refresh only its status. It counts as the one last worked in (`focusRepo`), which part 29
needs for the commit box.

- Unstage sends the old path of a staged rename too, or half of it stays staged.
- Discard deletes for good, so its rule is stricter than the current app's. Take the files when the button is pressed.
  After Yes look at the status again: a file is sent only when it is still unstaged and still of the same kind, tracked
  or untracked. An untracked file that was committed or staged while the question was open must not be deleted. Nothing
  left: say so and write nothing.
- The question's words are in `discard`: one file or several, tracked or untracked, the repository's name when there
  are several. Compare them letter by letter.
- After a discard tell `filesWritten`: clean editors read again, and one with unsaved edits says that its file changed.
  Discard does not touch the unsaved text itself, in any window.
- A submodule has no Discard, and "Discard all" leaves submodules out. Check what the current app does there: it passes
  every file of the group. If it sends them too, leave them out here and write it into `library-gaps.md`.
- While something runs in the workspace (`busy`) the buttons and keys are off.

**2. The list.**

- The buttons of a row: Stage, Unstage, Discard changes, Resolve in merge tool. Those of a heading: Stage all, Unstage
  all, Discard all, Resolve... The merge tool is part 40's and the list of conflicts part 39's: both stay off, with
  the part's number as in `FilesMenu.waiting`.
- A click selects. A double click, Return or Space stages or unstages. Delete and Backspace discard, only in Changes.
  Space or Return on a button of a heading presses that button and does nothing to the selected row.
- After staging the selection follows the file to the other side; when it is gone the row beside it is selected
  (`ChangeSelection.resolve`, there already). Holding Return must not stage row after row: a held key counts once.
- A selected file shows its diff in part 31. For Back, tell `NavigationStore.record(.change(...))` when someone
  selects one, and answer its `showOther`: the panel with that row, or `.gone` when it has no change any more.
- `EarlyKeys` holds typing keys while a file or list is on its way. Delete typed right after Back must never reach the
  list and ask for a discard; after a click on a row it must. A test for both.
- G29: 2 to 6 points between the sections of a lazy `NListRegion`. Close it in the library first, with a scenario.
- 3,000 changed files: only rows in view are made, and one status that comes in does not build the others again. Measure
  a refresh and the memory, and write both down.
- A repository's row has five buttons in the current app: branch (38), Sync (30), Commit (29), Refresh and "..." (30).
  Build Refresh with its turning icon, its path and its "submodule" or "worktree" tag, and leave the others out until
  their parts. With one repository they sit in the panel's title.
- "Scan Again" looks for repositories again (`rediscover`); check that `refresh` does that too.

**3. The menus.** `rowMenu` in `RepoSection.svelte`, by group. Shelve Changes... is part 42's, the items of a submodule
are part 48's: off, with their numbers. A right click does not select the row. Copy Path copies the path in
the repository, and says "Path copied". A header's menu: Set as Active Repository and Copy Repository Path.

**4. Ignoring.** `gitignore.ts` is pure: port it with every test. The submenu is in the Files panel too, where part 15
left "Add to .gitignore" waiting: one maker for both.

- The core writes the file. When it answers with tracked files, ask "Remove from Git?" and only then `untrack_files`.
  They stay on disk: check that on the disk.
- Edit .gitignore creates it empty when it is missing, and opens it as a tab that stays, through `FilesInEditor.open`.
- If `.gitignore` is open with unsaved edits, the core's line goes to the disk and the editor says that its file
  changed. Nothing typed may be lost.

**5. Others.** "Show in Changes" of the Files panel, the commands for it and the MCP state (`get_app_state`): look for
what waits for this part in `FilesMenu`, `WaitingCommands` and `CommandReasons`.

**Try in the app**, each compared with `git status --porcelain=v2 -z` and with the bytes on the disk:

- stage, unstage and discard in two repositories, with the other one active;
- a rename, a deletion, a file staged and changed again, a changed mode, a file that became a link;
- names with é, a tab, a quote, a leading dash, a star, and a `:` in front, which git reads as magic;
- an untracked link to a folder: discard removes the link, and everything in the folder stays;
- an untracked folder with a repository in it: that repository is not listed there and not deleted by "Discard all";
- a repository without a commit; one in a merge; a file without rights to read; a hook or lock that makes git fail;
- a discard whose question is open while the file is committed from a terminal;
- a file with unsaved edits in this window and in another one (`test_window` picks it);
- "Discard all" with 3,000 files, tracked and untracked, and the same count in the question.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the sections, the selection across repositories and the actions.
3. Build the list, as a tree and flat, with its menus and Undo after a discard.
4. Port the ignore actions. Extend the scene `changes-messy`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `SectionsTests`, `FileStatusTests`, `GitignoreTests`, `RepoSelectionTests` from the web tests; stage, unstage
  and discard on the messy demo, compared with `git status`.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A renamed file, a deleted one, a
  conflicted one; 3000 changed files; Selecting over two repositories; Names git quotes: é, tabs, quotes.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Stage and discard in two repositories.
- Do not tick README Status: the advisor does after the merge.
