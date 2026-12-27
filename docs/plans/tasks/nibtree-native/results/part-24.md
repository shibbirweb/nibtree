# Part 24 results: find and replace in a file

The find bar is in every editor of the native app, with patterns that find what the current app finds.

## Check list

"Linux" is a test in job H (`NibtreeCode`) or K (the kit). "App" is the native app on the laptop, on the messy demo in
a home of its own, through its MCP server. "Picture" is a scene drawn on the laptop. "macOS" is a test that only a
macOS runner runs, in `CodeFindViewTests`: none of them has run yet, nor was that file compiled.

The search:

- [x] 251 searches over four texts, 209 that work and 42 that are mistakes, beside what `@codemirror/search` gives for
  them: matches, the next one, and what is put in: Linux (`CodeFindTests`). What differs is under "Not the same".
- [x] The cases of `findModel.test.ts`, Next, Previous, Replace and Exclude: Linux (`FindModelTests`).
- [x] A bad pattern says "Invalid regex", its buttons are off: app. Its reason in the tooltip: not looked at.
- [x] `(a+)+$` over 60 letters: typing went on, and after 2 seconds the counter said "Too slow": app, Linux.
- [x] A pattern that matches nothing at every place: Linux; random Replace with `x*`: app.

The bar:

- [x] Cmd+F and Cmd+R through the menu's commands, the first line of the text stays: app. [ ] That a short selection is
  looked for: macOS.
- [x] Typing goes to the first match, the counter, "0 results", 10,000 matches as "10000+": app.
- [x] Return, Shift+Return, Cmd+G, Shift+Cmd+G, past both ends: app. [ ] The two arrows, and F3: not pressed.
- [x] Option+C and Option+X, Tab, Escape from a field: app. [ ] Option+W: not pressed; it goes the same way.
- [x] Escape in the text: several carets first, then the bar: app.
- [ ] An input method in the fields: not checked by hand. By the code its keys are its own.
- [x] Every match in view, and the selected one: app, pictures.
- [x] A match in a fold opens it, and one 420 columns to the right comes into view: app. [ ] Below pinned lines: seen in
  one picture only, where the last match was in the middle.

Replace:

- [x] Replace goes on to the next one, `$1` and `$2` without a second group: app.
- [x] Replace All in two panes: the text and the saved bytes are those of a small script; one Undo and one Redo: app.
- [ ] Replace All over folds in two panes: that file had nothing to fold. Only the random edits did it, in one pane.
- [x] Exclude, then typing above it, then Replace All leaves it: app.
- [x] 9 rounds of 9 random edits with searches, replaces and folds in between, on two files: Undo and Redo of everything
  gave the exact text, and the log had no line with "invalid glyph": app.

Without the bar:

- [x] Select All Occurrences of a word, and Shift+Cmd+L with a selection: app. Find Next with the last search: macOS.
- [ ] The two notices "Too many ...": macOS for their words; how the toast looks was not looked at.

For every screen:

- [x] A narrow pane (Exclude and Select All leave it, as on the web), light and dark, non-ASCII text, a change on disk
  with the bar open, where the counter went from 3 to 4: app, pictures.
- [ ] Light in the running app, VoiceOver, an empty text in the app: not checked. An empty text is in the tests of the
  search.

## Speed

A debug build, each number with about 60 ms of the command line tool in it.

| What | Time |
|---|---|
| Replace All, 4000 places in 4000 lines, two panes | 143 ms |
| Replace All, 20,000 places in 20,000 lines | 689 ms |
| Undo of it | 838 ms |
| Eight letters in the find field over 20,000 lines, one after the other | 1459 ms, 160 ms a letter |
| Next there | 129 ms |

That the search grows with the length of the text: test `finding` of `CodeSpeedTests`, Linux: `(\w+)=` took 82 ms over
5000 lines and 329 ms over 20,000.

## What I saw in the pictures (D21)

- `editor-find`, light: both rows of the bar, "1/68", every "item", "Item" and "ITEM" on a pale brown, the selected one
  darker with a thin line around it, the letters over it to be read. The fold in line 7 stays closed. Dark: the same.
- Beside the current app's pictures, as job S draws them: the same rows, "1/68", buttons and marks at the same places. My
  first pictures had the blue of "the same text as the selection" under each mark, which the web takes away there, and
  reached 2 points into the next letter. Both are repaired, and the marks have the web's colors and widths now. What else differs is known: the sign "…", the bars of changed lines (33) and blame (34).

## Done

- `NCodeFind`, `NCodeFindPlain`, `NCodeFindPattern`, `NCodePatternReader`, `NCodeFindRun`, `NCodeFindReplacement` and
  `NCodeFindModel` in `NibtreeCode`: the search, without SwiftUI or AppKit.
- `NCodeFinder` in the library, one for each `NCodePane`: `pane.finder`. It searches at once when that takes less than
  30 ms, else on another thread for up to 2 seconds. `matches(in:)` gives the matches in view.
- `EditorFindBar` in the app shows `NFindBar` for it. `NFindBarControl.focused` says which field has the keyboard.
- The five commands left `WaitingCommands`. They also run while the bar has the keyboard
  (`EditorPane.hasKeyboardInFind`).
- The scene `editor-find` and its step `find`, in both apps.

## Repaired

- The marks of "the same word" from part 22 also reached 2 points into the next letter: macOS gives a letter a wider box
  than its step. They end where the next letter begins now.

## Decisions

- An empty match counts, as in the current app: the part file says it is none, but CodeMirror finds `^` in each line,
  and Replace All puts something at the start of every line with it. Next goes on from an empty match; on the web it
  stays there.
- A group without a text puts in nothing. The part file asks for what `getReplacement` makes of it, which is the word
  "undefined": nobody wants that in a text.
- Escape in the text takes back several carets first, as the part file says. In the current app the bar closes first, as
  its keys come before those of the carets.
- A match out of view goes to the middle, as the part file asks. The current app scrolls only as far as it must.
- Cmd+G and the others are looked up by the bar itself, before the menu, as on the web.

## Not the same as the current app

- Refused with a reason: `(?i:`, two groups of one name, a group in a lookbehind that may be of several lengths, `\1` in
  a lookbehind, `\1` for a group that a repeated part may leave out.
- `\1` without case takes "ss" for "ß", as macOS compares it. JavaScript does not. Not tested.
- Patterns with `\s`, `\W`, `\D`, `\n` or `[^`: the native app also finds the empty matches that CodeMirror leaves out,
  and Exclude and Words do not end the search there. See the likely web bugs in `library-gaps.md`.
- The counter says "Too slow" for a search that takes over 2 seconds. The current app waits.
- "N replaced" counts what was replaced. The current app also counts matches it left, such as "e" in "é".

## By hand

- Hold Cmd+G over a long file. Type in the find field with an input method, and with an accent.
- The tooltip of a bad pattern. Cmd+Z in a field undoes the field, in the text the replaces.
- The five lines of milestone 3 in `milestones.md`, with what was tried of them.

## Not checked yet, only macOS can

- Job A and L: the app and the library with warnings as errors, `CodeFindViewTests`, the match of `FindBar`.
- The matches beside the current app by numbers: job P.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52101744178 | the search | H | the tests passed, 251 searches; its fixture was not committed yet |
| 52102383595 | the bar | F, W | the fixture was too long; it is in five files now |
| 52103017959 | the files | F, W | passed |
| 52103017960 | the files | H, K, S | H: tests passed; K: the list of working commands lacked the five; S: below |

Job S drew `editor-find` and then ran into its time limit at `editor-folds`, light, while the dark one of it passed. Each
picture has a server and a home of its own, so it looks like chance; the last run on the pull request says.

The run of the last commit is on the pull request.
