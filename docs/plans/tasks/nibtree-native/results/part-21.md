# Part 21 results: several carets, the Code menu and Go to Line

The part stopped at its clean stop, after carets (1) and commands (2). Typing aids (3) and completion (4) are left.

## Check list

"Linux" is a test in job H (`NibtreeCode`) or K (the kit). "App" is the native app on the laptop, on the messy demo in a
home of its own, through its MCP server. "macOS" is a test that only a macOS runner runs.

`test_key` and `test_click`:

- [x] A letter, Delete, the arrows, Option+arrow, Escape, Cmd+/ and Cmd+Z reach the editor behind all windows: app.
- [x] Return and Escape reach the dialog that is open, and what is typed goes into its field: app.
- [x] `test_click` with `modifiers` (Option+Shift+click) and with `toX` and `toY` (a drag): app.
- [x] Copy and paste in an editor use a clipboard of their own there, so the owner's is not touched: app.

Several carets:

- [x] Option+Shift+click adds a caret, a second one takes it away; Escape goes back to the main one: app.
- [x] "é", an emoji and letters typed at three carets, Backspace, one Undo and Redo: app; the changes: Linux.
- [x] Left, by words, with Shift, to the end of a line, up and down through a line that starts with a tab: app.
- [x] Return at three carets; Tab: app and Linux.
- [x] Option+drag selects a rectangle by columns, also over a tab, an emoji and lines that are too short: app.
- [x] Copy of three selections; paste of three lines into three carets, and into one: app and Linux.
- [x] Copy, paste and cut of whole lines without a selection: app and Linux.
- [x] Cmd+D ten times takes ten whole words "cat" and leaves "cats" alone; round at the end: app, Linux.
- [x] Two panes of one text with two and three carets: each keeps its own while the other types; undo and redo: app.
- [x] A caret in each of 40 lines by a drag, in a file of 20,000 lines, a letter and Undo: app.
- [x] Work at many carets grows with the text and not with its square: `CodeSpeedTests`, Linux. With a caret in every
  second line, 5000 and 20,000 lines: a letter 0.0002 and 0.0008 s, comments 0.0007 and 0.0029 s, copying lines 0.0011
  and 0.0047 s, sorting 0.0029 and 0.0144 s. This is the pure work, without drawing.
- [ ] The growth of Cmd+D: not measured.
- [ ] Words of an input method and dead keys at several carets: not checked by hand, as `test_key` has no input method.
  Test `composing`: macOS.
- [ ] The cross of the pointer while Option is held: not checked, a screenshot has no pointer.
- [ ] Page Up and Page Down with several carets: only the main one stays. The current app moves all.

The Code menu:

- [x] Line comment in TypeScript, Ruby, Kotlin and Dockerfile, on and off; Ctrl+Shift+A: app.
- [x] Duplicate, Toggle Case, Move Line Up and Down, Indent, Join Lines, Delete Line, and Option+Shift+Down with two
  carets: app. Unindent: Linux only.
- [x] Sort Lines over 20,000 lines: under a second and a half with two calls of the tool, and Undo gives the same text:
  app.
- [x] Go to Line by Cmd+L with `2:3`, its label, start and error; Cmd+Option+G, Escape; the keyboard is in the editor
  again after it: app and Linux.
- [x] The items are off without the keyboard in an editor: Linux. Custom keys: `EditorKeyPlanTests`, Linux.
- [ ] A key pressed with the app in front, where macOS asks the menu bar itself: not checked. By the code one of the two
  runs a command, never both.
- [x] View > Detect Indentation turns its check mark off: app. Whether an open editor then indents by the setting was
  not looked at.

For every screen: long text, two panes, light and dark, non-ASCII: app. A small window, word wrap with several carets
(its command comes in part 22) and a change on disk meanwhile: not checked.

Not begun: closing brackets and quotes, bracket matching, indent on input, drag of selected text, completion.

## What I saw in the pictures (D21)

Screenshots of the served app and the scenes `split-right` (dark) and `editor-file` (light), drawn on the laptop:

- Three carets, one under the other, each with its line highlighted and its number bright. Ten after ten words "cat".
- The rectangle over six lines: every selection has soft corners and its caret at the end.
- Two panes in dark and light: the carets show only in the pane with the keyboard, the highlighted lines in both.
- The Go to Line dialog with its label, a wrong text, the red line under it and Go turned off.
- The scenes show their text from line 1, colored, as before.
- A caret at the start of a line was cut in half: macOS leaves a clip behind. Fixed, and looked at again.

## Done

- `NCodeCarets`, `NCodeChanges`, `NCodeEdits` (now for all carets), `NCodeWords`, `NCodeColumns` and `NCodeHistory`.
  They are in `NibtreeCode` and not in `Logic/` of `NibtreeUI`, as the part said: there Linux tests them.
- `NCodeEditorCarets`, `NCodeEditorCaretPaint`, `NCodeEditorMouse`, `NCodeEditorClipboard`: the text view. All carets
  are drawn in `NCodeEditorCaretPaint`, the main one too, for part 22.
- `NCodePane.run`, `onkey`, `carets`, `caretLines`, `selectsColumns`, `pasteboard`.
- Kit: `LineTarget`, `FilesInEditor.run` and `goToLine`, `KeyboardOwner.codeEditor`, `EditorSelection`. The tool
  `get_editor_selection` gives all carets, as in the current app.
- App: `MainWindow.runEditorKey`, the Code menu in `CommandRunner`.
- Backspace in the space before a line takes a step of indentation, as on the web, with one caret too.
- Escape makes a selection a caret, as CodeMirror does.

## Decisions

- `editorKeyPlan.ts` has no twin: `KeyRouter` is asked for each key with Cmd, Ctrl or Option before the editor sees it,
  and the editor has no keys of its own for commands then. Its cases are in `EditorKeyPlanTests`.
- macOS asks the monitors for keys in no fixed order (tried in a small program). So `test_key` does not use one: what
  dialogs leave comes to the menu bar, which gives it to the window.
- `NavigationTests` are not here: `navigation.ts` jumps between change marks, which part 33 brings.
- The status bar with several carets shows the main one, as `editorStatusOf` does.

## Not the same as the current app

- Move Line at the end of the text: CodeMirror drops the carets of the lines that cannot move. Here they stay.
- Toggle Case with two carets in one word changes it once; CodeMirror puts it in twice.
- Cmd+D compares unit by unit; CodeMirror also finds another spelling of an accent, and stops after it.
- Line comments inside the tags of `.tsx` are `//`; the current app uses `{/* */}` there.
- The line of a caret stays highlighted with a selection. The current app highlights it only without one: part 22.

## Left

- Section 3, typing aids: each follows its setting.
- Section 4, completion. Escape must close its list before it takes carets away (`NCodeEditorText.doCommand`).
- G16 stays open for bracket matching and syntax selection.

## By hand

- With the app in front: Cmd+/, Option+Up, Cmd+D and Cmd+L each do their work once.
- Two carets, then Option+E and E: "é" at both.
- Hold Option over the text: the pointer is a cross.
- Edit a real file for a few minutes with the usual keys.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52055732776 | first of the PR | F, W | passed |
| 52055732373 | first of the PR | K | 685 of 686 tests: the list of working commands in `MenuSpecTests` lacked the new ones |
| 52055732373 | first of the PR | H | did not build: its tests are built for release, so without `@testable` |
| 52056120921 | `793b3205` | F, W | passed |
| 52056120946 | `793b3205` | K, H | passed, 686 tests of the kit and 44 of `NibtreeCode` |

The run of the last push is on the pull request (#298). Nothing of macOS was there when this was written: the tests
`CodeCaretsViewTests` and those of `native/App`, and the match of `CodeEditor`, are not checked yet.
