# Part 21 results: several carets, the Code menu, Go to Line, typing aids and completion

Three sessions did carets (1), commands (2), typing aids (3) and completion (4).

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
- [x] The growth of Cmd+D: 0.00005 s for 5000 lines and 0.0002 s for 20,000, `CodeSpeedTests`, Linux.
- [ ] Words of an input method and dead keys at several carets: not checked by hand, as `test_key` has no input method.
  Test `composing`: macOS, passed in run 52062930097.
- [ ] The cross of the pointer while Option is held: not checked, a screenshot has no pointer.
- [x] Page Up and Page Down move all carets by the rows in view, also with Shift: app. Test `pages`: macOS.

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

Typing aids (second session):

- [x] A bracket gets its other side only before space, a closer or the end; typing over it; Backspace between both; a
  selection in brackets and quotes, at three carets: app and Linux.
- [x] Quotes: not behind a word (`it's`), not in a string; `"""` in Python, letters before a string: Linux.
- [x] `}` goes under the line of its opening bracket, `else:` under its `if`, `</div>` under its `<div>`: app
  (TypeScript, Go with tabs, Python, HTML). `case`, `default:`, `end`, `endif`, XML and tags in `.tsx`: Linux.
- [x] The bracket beside the caret and its other side are marked, green, and red without another side: app.
- [x] Two panes of one text type brackets in turns; each keeps its caret; undo and redo give the exact text: app.
- [x] 12 rounds of 30 random edits with brackets, quotes and `else`, six in a `.txt` and six in a `.ts` file, each
  undone and done again to the same text: app.
- [x] A `}` at the end of 13,000 lines: 0.17 s with the tool's own 0.1 s, and Undo gives the same text: app. The work
  alone is 0.0005 s for 5000 lines and 0.0019 s for 20,000: Linux.
- [ ] Turning the settings for closing and matching brackets off while an editor is open: not checked in the app, as it
  has no settings screen yet. Test `off`: macOS.
- [ ] Drag of selected text: not checked. A drag would take hold of the owner's real pointer. By the code all that
  macOS changes in one drop is one step (test `together`: macOS).

Completion (third session), in the app unless it says otherwise:

- [x] The list opens after a letter in `.ts` and `.rs`, by Ctrl+Space, under the start of the word.
- [x] Return and Tab take a word, Down first another one; one Undo gives the typed letters back, Redo the word.
- [x] At three carets the word goes in at all three; Escape closes the list and leaves the three carets.
- [x] Escape, then Return starts a line. Left, a click beside it, a click in the toolbar, another tab, Undo and
  Backspace up to the start of the word close it; Backspace within the word keeps it.
- [x] At the right edge it lies over the panel beside the editor, at the bottom it goes above the line.
- [x] More rows than fit: they scroll, Page Down goes 8 rows, a thumb shows where.
- [x] A letter in a file of 20,000 lines takes as long with the list as without it (0.148 s for a call of the tool,
  0.1 s of it the tool's own wait).
- [x] The words, their order, kinds and marks are the web's in 49 texts: `CodeOffersTests`, Linux.
- [x] The random edits with undo and redo, also with an open `.ts` file and words typed so that
  lists open and close: 13 rounds of 30 in `.ts`, 5 in `.html` and 6 in `.txt`, the same text after each.
- [ ] An input method, the other pane, a read-only text and the settings: `CodeOffersViewTests`, macOS.
- [x] The list opens at the end of a file longer than its view, after the first letter and after a Return that scrolls,
  also in the lower of two panes.
- [ ] The same with word wrap: test `wrapped`, macOS. The app has no command for it before part 22.
- [x] A click on a row takes it; tags in HTML, a property with its `: ` and then its values in CSS, names in Python.
- [ ] The wheel, over the text or over the list: not tried, as the tools have none.

## What I saw in the pictures (D21)

Screenshots of the served app and the scenes `split-right` (dark) and `editor-file` (light), drawn on the laptop:

- Three carets, one under the other, each with its line highlighted and its number bright. Ten after ten words "cat".
- The rectangle over six lines: every selection has soft corners and its caret at the end.
- Two panes in dark and light: the carets show only in the pane with the keyboard, the highlighted lines in both.
- The Go to Line dialog with its label, a wrong text, the red line under it and Go turned off.
- The scenes show their text from line 1, colored, as before.
- A caret at the start of a line was cut in half: macOS leaves a clip behind. Fixed, and looked at again.

- Third session: the list dark under `to` with the typed letters in the accent color and the first row selected; three
  carets with the list under the last; the list over the edge of the editor's pane; light, above the line at the bottom
  of the window with its thumb and the ninth row selected. HTML, CSS and Python: badges `t`, `c` and `f` in green, red
  and orange, none for keywords and words of the text.
- Second session, dark and light: the two marked brackets, first drawn too wide to the left, then as wide as a letter.
  Three wrapped words, selected, with their quotes outside. Two panes with a stray `)` in red in the one with the
  keyboard only.

## Repaired

- With scroll bars that take room (macOS "always", or a plain mouse) the editor's text could end as high as its room,
  and did not scroll: a bar came while the text was sized. A completion list then closed as soon as it opened, which
  the test `arrows` found on CI. Seen with a small program that has the editor's sizes, not in the app, as this laptop has
  the other bars. The editor now always has overlay bars, as `NTextArea` has. The diff and the merge panes are G41.
- Page Up and Down of an editor without a window stopped the program: `visibleRect` is far larger than an `Int` there. A
  page is now the height of the scroll view. The advisor asked for a repair of the test only, but the code before gave a
  wrong page outside a scroll view; in the app both are the same.
- Undo of composed words at several carets left the first letter ("ak"), found by the macOS test `composing`. A
  composed step did not join the one before it when there were several carets.
- With one caret too, a word committed long after the last key could become a step of its own: whether something is
  composed was asked when macOS may have ended it already. It is noted before now.
- Composing that is given up leaves the steps as they were, those to do again too. Composing is a step of its own, also
  right after a typed letter; CodeMirror joins it to that one. All four are in `CodeHistoryTests`, Linux.
- A plain click in the other pane moved its caret but not the keyboard in a window that is not in front.

## Done

- `NCodeCarets`, `NCodeChanges`, `NCodeEdits` (now for all carets), `NCodeWords`, `NCodeColumns` and `NCodeHistory`.
  They are in `NibtreeCode` and not in `Logic/` of `NibtreeUI`, as the part said: there Linux tests them.
- `NCodeEditorCarets`, `NCodeEditorCaretPaint`, `NCodeEditorMouse`, `NCodeEditorClipboard`: the text view. All carets
  are drawn in `NCodeEditorCaretPaint`, the main one too, for part 22.
- `NCodeSource` (the text piece by piece, with its inks), `NCodeClosing`, `NCodeOutdent`, `NCodeTags`, `NCodeBrackets`
  and `NCodeTyped`, all pure. `NCodeEditorTyping` and `NCodeEditorMoves`: the text view. `NCodeAids` on `NCodePane` says
  what is on; `FileView` sets it from the settings.
- `NCodeOffer...`, `NCodeNearWords` (the words, pure), `NCodeEditorOffers` (when the list opens, its keys),
  `NCompletionList` with its look and its view.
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

- The words of the languages come from a script (`bun run ui:swift:words`), which job H runs like the one for the inks.
  The names of the CSS properties are happy-dom's: the web asks the browser for them, whose list changes.
- `CompletionList` is a new component of `ui/web` too, only for the match: every Swift component has a web twin. The
  current app goes on with CodeMirror's list. Its `max-width` became a token.
- The list is a view of its own over the window's content, not a popover: it takes neither the keyboard nor its layer.
- Selected text dragged into the other pane is copied, as on the web. Moving it would be two steps to undo.
- Typing aids look at the inks, as there is no syntax tree. A letter that cannot matter costs a look at its line.
- The two colors of the marked brackets are constants from CodeMirror's base theme, as on the web, not tokens.
- `test_type` puts its whole text in at once, so typing aids need one call for each letter.

## Not the same as the current app

- Completion: a snippet (`function` with its braces) is only its keyword. The web's jump from field to field is missing.
- The names of a scope are listed as words of the text, so without their badge.
- `<` in Markdown opens no list of tags, and in PHP only the words of the text are offered.
- Scroll bars of the editor show only while it scrolls, also where macOS is set to show them always.
- A scroll closes the list; on the web it moves along.
- All rows scroll; the web shows 100 and dots.
- The web asks its syntax tree where the caret is; here inks and signs say it. In half-written code the two may differ.

- Names of HTML and XML tags beside the caret are not matched. The current app marks both names.
- `{` on a line of its own in Rust stays; the current app moves it a step deeper.
- A line whose right place cannot be told from brackets, first words or tags stays as it is. The current app moves it.
- A bracket whose other side is more than 10,000 units away has no mark. In most languages the current app finds it.

- Move Line at the end of the text: CodeMirror drops the carets of the lines that cannot move. Here they stay.
- Toggle Case with two carets in one word changes it once; CodeMirror puts it in twice.
- Cmd+D compares unit by unit; CodeMirror also finds another spelling of an accent, and stops after it.
- Line comments inside the tags of `.tsx` are `//`; the current app uses `{/* */}` there.
- The line of a caret stays highlighted with a selection. The current app highlights it only without one: part 22.

## Left

- Snippets with their fields, if the owner wants them.
- G16 stays open for syntax selection and the names of tags.

## By hand

- With the app in front: Cmd+/, Option+Up, Cmd+D and Cmd+L each do their work once.
- Two carets, then Option+E and E: "é" at both.
- Hold Option over the text: the pointer is a cross.
- Select a word and drag it to another line, then Cmd+Z once: it is back. Also from one pane to the other.
- Write a word with an input method, wait a second before you choose it, then Cmd+Z once.
- Type in a file with the list open: Return, Tab, Escape, and the wheel over it.
- Edit a real file for a few minutes with the usual keys.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52055732776 | first of the PR | F, W | passed |
| 52055732373 | first of the PR | K | 685 of 686 tests: the list of working commands in `MenuSpecTests` lacked the new ones |
| 52055732373 | first of the PR | H | did not build: its tests are built for release, so without `@testable` |
| 52056120921 | `793b3205` | F, W | passed |
| 52056120946 | `793b3205` | K, H | passed, 686 tests of the kit and 44 of `NibtreeCode` |
| 52056625459 | `ec5aff53` | K, H, A | passed |
| 52056625459 | `ec5aff53` | L | 831 of 832 tests, `composing` failed; no match ran because of it |
| 52058926895 | `a82d8451` | K, H | passed, 59 tests of `NibtreeCode` |
| 52059730123 | `cfb44c59` | F, W | one line of code had 126 columns, repaired after `fb7deeba` |
| 52059730057 | `cfb44c59` | K, H | passed |

| 52060547519 | `735def79` | L | died in `pages`: `visibleRect` of a view without a window |
| 52062930097 | `a8e1802a` | K, H, A | passed |
| 52062930097 | `a8e1802a` | L | 853 of 854 tests, `composing` and all of `CodeTypingViewTests` passed; `pages` failed |
| 52064716421 | completion | L | the new view tests let go of their window, and the word lists were not there yet |
| 52065828366 | word lists | K, H | passed, 71 tests of `NibtreeCode`, all 49 texts |
| 52065828366 | word lists | Rust on macOS, Linux | passed |
| 52066430935 | `66d7197e` | K, H, A, Rust, S | passed |
| 52066430935 | `66d7197e` | L | 871 of 872 tests, `arrows` failed, see "Repaired"; no match ran because of it |
| 52069778619 | `1080f1c6` | all but L | passed |
| 52069778619 | `1080f1c6` | L | all tests passed; the match stopped, as the harness did not read two props of `CompletionList` |
| 52065828718 | word lists | F, W | the line standard: one script and one file of results too long, now split |

The run of the last push is on the pull request (#298). Not checked yet, as only macOS can: the match of `CodeEditor`
and of the new `CompletionList`, which has not run once. What stopped it is now a test on Linux too
(`checkedScenarios.test.ts`): each prop is tried by a scenario and read by the harness.
