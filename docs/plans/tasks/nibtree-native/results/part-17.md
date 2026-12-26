# Part 17 results: opening, editing and saving files

## Check list

Opening:

- [ ] A click in the Files panel shows the file's text; its colors follow its name.
- [ ] A binary file, an empty one, one of 1 MB, one of 4000 lines, one over 4 MB.
- [ ] A picture or a PDF says that its view is not there yet.
- [ ] Another tab and back: the caret, the scroll place and Undo stay.
- [ ] The place comes back after a restart and with Reopen Closed Tab.

Editing and saving:

- [ ] An edit marks the tab; Undo back to the text on disk takes the mark away.
- [ ] Save, Save All, Revert File.
- [ ] A save asked for while one runs writes the newest text; what was typed meanwhile stays unsaved.
- [ ] Windows line ends and a missing last line break stay as they are.
- [ ] Trim whitespace, final newline and trim final newlines, as one step of Undo.
- [ ] Auto save after a pause and when the editor is left.
- [ ] A file without write permission says so, and the text stays unsaved.

The disk:

- [ ] A change outside shows at once, and the caret, the scroll place and Undo stay.
- [ ] A change outside while there are edits asks before a save, and is said in the view.
- [ ] A file deleted while it is open, without and with edits, and then saved.
- [ ] A file that git ignores.

New File and unsaved text:

- [ ] New File, its title, Save inside and outside the workspace, Revert.
- [ ] Unsaved text comes back after closing the window, the folder and the app.
- [ ] With Remember unsaved changes off each of them asks.
- [ ] Quit during a save; a full disk.

Every screen: long and empty text, many tabs, two repositories, a small window, light and dark, non-ASCII text.
