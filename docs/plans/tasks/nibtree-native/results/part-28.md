# Part 28 results: Changes list

The Changes panel stages, unstages, discards and ignores, by its buttons, its keys and its menus.

## Check list

"Linux" is a test in job K (the kit). "Rust" is one in job R. "App" is the native app on the laptop, on the messy demo in
a home of its own, through its MCP server. "Picture" is one drawn on the laptop.

The core:

- [ ] Names are not patterns: stage, unstage, discard, roll back, commit, shelve, resolve, history.

Rows and headings:

- [ ] Stage, Unstage and Discard changes of a row; Stage all, Unstage all and Discard all of a heading.
- [ ] A double click, Return, Space; Delete and Backspace; Up and Down past both ends, from one repository to the next.
- [ ] Return or Space on a button of a heading presses only the button. A held key counts once.
- [ ] The selection follows a file to the other side, and goes to the row beside it when the file is gone.
- [ ] While something runs the buttons and keys are off.
- [ ] A repository's path, its tag, Refresh with its turning icon; Refresh in the title with one repository.
- [ ] Scan Again finds a new repository.

Discard:

- [ ] The question's words: one and several, tracked and untracked, the repository's name.
- [ ] A file that was committed or staged while the question was open stays.
- [ ] An open file: clean, and with edits, in this window and another one.
- [ ] A submodule has no Discard, also not in Discard all.

Menus and ignoring:

- [ ] The menu of a file by group, of a repository; a right click selects nothing.
- [ ] Add to .gitignore and to .git/info/exclude, in Changes and in Files; Remove from Git; Edit .gitignore.

Others:

- [ ] Show in Changes, Show Local Changes, Add to Git; Back and Forward to a row; Delete typed right after Back.

Edge cases:

- [ ] Two repositories with the other one active; a rename, a deletion, staged and changed again, a mode, a link.
- [ ] Names with an accent, a tab, a quote, a leading dash, a star, a leading colon.
- [ ] A link to a folder; a repository in an untracked folder; no commit yet; a merge; a file without rights; a lock.
- [ ] 3,000 files: the count, the time of a refresh, the memory.
- [ ] Long and empty text, a small window, scrolling, light and dark, a change on disk meanwhile.
