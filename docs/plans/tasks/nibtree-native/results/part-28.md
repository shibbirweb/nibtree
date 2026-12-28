# Part 28 results: Changes list

The Changes panel stages, unstages, discards and ignores, by its buttons, its keys and its menus.

## Check list

"Linux" is a test in job K (the kit); "real core" means with git and the disk. "Rust" is one in job R. "App" is the
native app on the laptop, on the messy demo in a home of its own, through its MCP server, compared with `git status`.
"Picture" is one drawn on the laptop.

The core:

- [x] Names are not patterns: stage, unstage, discard, roll back, commit, shelve, resolve, history: Rust. With git by
  hand the old way took `i.ts` and `d.ts` for `[id].ts`, `ab.txt` for `a*.txt`, and failed on `:x.txt`.

Rows and headings:

- [x] Stage by the button of the selected row; a double click; Return; Space: app. The other rows' buttons: the same code.
- [ ] Stage all, Unstage all, Discard all: not checked in the app, they show only under a real pointer. What they do is
  tested on the real core: Linux.
- [x] Down from one repository into the next, with the list scrolling along: app. Past both ends: Linux.
- [ ] Return or Space on a button of a heading presses only the button: not checked, by hand.
- [x] A held key counts once: Linux.
- [x] The selection follows a file to the other side, and goes to the row beside it when the file is gone: app, Linux.
- [x] While something runs, nothing more starts: Linux. That the buttons are grey then: not seen.
- [x] A repository's path, the tag "submodule", Refresh: pictures. [ ] The turning icon: not seen.
- [ ] Refresh in the title with one repository, Scan Again: not tried.

Discard:

- [x] The question's words: one and several, tracked and untracked, the repository's name: Linux; two of them: app.
- [x] A file that was committed or staged while the question was open stays: Linux, real core.
- [x] An open file with edits keeps them and says that the file changed on disk: app. [ ] In another window: not tried.
- [x] A submodule has no Discard, also not in Discard all: Linux.

Menus and ignoring:

- [x] The menu of a file by its group, and of a repository: Linux; of a file: picture. [ ] That a right click opens it
  and selects nothing: not checked, the tools have no pointer that hovers. The welcome screen's rows work the same way.
- [x] Add to .gitignore from the Files panel, Remove from Git, and the file is still on the disk: app, Linux.
- [x] Edit .gitignore, .git/info/exclude: the words and the first by Linux; not tried in the app.

Others:

- [x] Show Local Changes and Add to Git: app. Show in Changes opens the panel, as before.
- [x] Back passes over changes that are gone: app. To a row in a folded group: Linux.
- [x] Delete right after a click on a row, while an editor had the keyboard: the question comes: app. Right after Back it
  goes nowhere: Linux.

Edge cases:

- [x] Two repositories with the other one active; a rename; a deletion; staged and changed again; a file that became a
  link; names with an accent, a tab, a quote, a dash, a star, a colon: Linux, real core. A changed mode: not tried.
- [x] A link to a folder and one to nothing; a repository in an untracked folder stays: Linux, Rust.
- [x] A repository without a commit: Linux. One in a merge: app. A lock: the toast "Unstage failed" with git's words: app.
- [ ] A file without rights to read: not tried.
- [x] 3,000 files, discarded with their count in the question: Linux.
- [x] A small window, long names, light and dark: pictures. A change on disk meanwhile: app.

## 3,000 changed files

The list was never lazy: each status made all 3,067 rows again. A stack asks a scroll view for its natural height, which
makes every row, and so does a row whose body is a `switch`. Both are repaired in the library, with a test.

| Debug build on the laptop | Before | After |
|---|---|---|
| Rows made by one status | 3,067 | 32 |
| Processor time of one status | 1 s | 0.15 s |
| Working out the list | 4.7 ms | 4.7 ms |
| Memory with the list, after some statuses | 596 to 699 MB | 119 to 162 MB |

A status that comes in for one repository builds the rows of that one only (Linux).

## What I saw in the pictures (D21)

- `changes-messy`, `changes-messy-selected`, `changes-menu`, `changes-messy-small`, dark and light between them: the path
  is faint beside the name and cut first, the count and "Merging" stay whole, Refresh sits at the end, there is room
  between groups and repositories, "Resolve..." is grey. The selected row has Discard and Stage at its end.
- The menu: Stage, Discard Changes... in red, Add to .gitignore with an arrow, Shelve Changes... grey, Copy Path.
- The running app: the question over the dimmed window, the toasts with the repository's name.
- Not compared with pictures of the current app side by side: job P does that on a Mac.

## Done

- The core: `--literal-pathspecs` for every command that gets names; `:(literal)` for a commit, as git hands the option
  on to hooks.
- The kit: `ChangePaths`, `DiscardWords`, `Gitignore`, `IgnoreMenu`, `ChangesMenu`, `ChangesHost`, and `ChangesStore` with
  its actions. `workedIn` is the repository for the commit box (part 29); `serve` connects Back and Forward.
- The app: `ChangesRow`, `ChangesRepositoryRow`, `ChangesPanelMenu`; the scenes `changes-messy-selected` and
  `changes-menu`, and the step `openChangeMenu` in both apps.
- The library: G08 and G29, see `library-gaps.md`; `disabled` for a button of an `NFileRow`, and its right click.
- `test_click` reaches what scrolls in a window behind others, and names the view it hit.

## Decisions

- After the yes of a discard the status is read again, and only what is as it was asked about is sent. The rest is told.
- Keys with Command, Control or Option do nothing in the list; the current app takes Cmd+Return for Return.
- Two spellings of an accent are two files, also for the selection.
- The gap between a repository's name, tag and path is 4 points, that of the row, where the current app has 6.
- The rows of a conflict have their button, but grey, until part 40.
- A heading no longer has the button "Set as active repository", as in the current app: it is in the menu.

## Labels and keys compared with the current app's source

"Discard Changes in 3 Files", "Unstaged changes to a.ts will be lost. This cannot be undone.", "Add to
.git/info/exclude"; Space, Return, Backspace.

## By hand

- Stage and discard in two repositories, by the buttons of the rows and of the headings.
- A right click on a file and on a repository; the submenu Add to .gitignore there.
- Tab to a button of a heading, then Space: only that button acts.

## Not checked yet, only macOS can

- Job L: the new tests of `ListRegionTests` and `FileRowTests`, the match of `ListRegion`, `FileRow` and `Text` with the
  scenario `list-region-sections`.
- Job A: the tests of the app. Job RM. Job P: the pictures beside the current app's.

## CI runs

The run of the last commit is on the pull request, #305. Before it, the line standard and the length of a wiki page failed
once each and are repaired.
