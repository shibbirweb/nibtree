# Part 13 results: the welcome screen

## Check list

"Kit" is a test of `native/Kit` (job K, Linux). "Window" is a test with a real window in `native/App` (job A), "library"
one of `ui/swift` (job L) and "scene" a picture of both apps (jobs A and P): these need macOS.

Projects:

- [ ] Workspace files, workspaces and folders in one list, each kind with the last one first
- [ ] Two letters and a color for each, the color that glows in the header once it is open
- [ ] Type to filter by every word, in the name and in the path; nothing matches; Escape clears
- [ ] Up, Down, Home, End, also past both ends; a new search starts at the top; the picked row scrolls into view
- [ ] Return opens, Cmd+Return in a new window; Delete and Cmd+Backspace on an empty search remove
- [ ] The pointer picks, a list that scrolls under it does not; click opens, Cmd+click in a new window
- [ ] The menu of a right click and of "...": Open, Open in New Window, Reveal in Finder, Copy Path, Remove
- [ ] Open, and "..." beside the search: Open Workspace from File, Open Folder in New Window
- [ ] A folder, several folders, a workspace file and another file dropped on the window
- [ ] No recent projects: the greeting with three tiles; a `state.json` that cannot be read: its notice

Customize, Learn, the sidebar:

- [ ] Theme, color theme, both font sizes, rounded panels: at once and saved, a slider once at the end of its drag
- [ ] Documentation and Keyboard Shortcuts open
- [ ] The version, Star on GitHub, Report a Bug, Request a Feature

Edge cases:

- [ ] No recent folders; 100 of them; names over 80 characters; one that is gone; two with the same name
- [ ] A small window; light and dark; non-ASCII names; another window that changes the list
- [ ] A window that opens a folder at the start shows no welcome screen before it
