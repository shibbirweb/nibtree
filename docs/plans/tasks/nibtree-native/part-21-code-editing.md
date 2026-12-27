# Part 21: Editing code

## Goal

Everything the hands do in the editor: several carets, column selection, brackets, comments, line commands, word
completion, indentation, Go to Line, drag of text.

Features begun or continued, not finished: `code-editing` (until part 23).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-20.md`.
- `library-gaps.md`: G16.
- What it must do, in `docs/wiki/`: `usage/Editing-Code.md`, `developer/How-Editing-Code-Works.md`.
- `src/lib/editor/textCommands.ts`, `editorCommands.ts`, `wordCompletion.ts`, `indentation.ts`, `indentDetect.ts`,
  `cursor.ts`.
- `src/lib/commands/editorKeyPlan.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NCodeEditor` is an `NSTextView` on TextKit 1. AppKit can select several ranges but does not type at several carets,
  so that is work here.
- The editor's additions are `NCodeEditorExtension`: a function that gets the text view.
- Components it is made of: `NCodeEditor`, `NMenu`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-27, while part 20 ran. **Order**: carets (1), commands (2), typing aids (3), completion (4). After 1 and 2
is a clean stop: if the session is over half full there, end with everything pushed and name what is left.

**First, `test_key`**: in the served app it does not reach the editor (part 20 found it). It posts to the app's queue,
and macOS gives a key only to a key window, which an app behind all others does not have. This part is about keys, so
repair that before the rest: with no dialog and no menu open, give the event to `window.sendEvent`, for a key with Cmd
first to `performKeyEquivalent`, while `TestTools.clicked` names the window. Never `CGEvent`, never `activate`. Then a
letter, Delete, the arrows, Option+arrow, Escape and Cmd+/ must work there, also with a dialog over the window. Add
`shift` and `alt` to `test_click`, and a drag from one point to another.

**What is there already** (library): `NCodeEdits` has Tab, Shift+Tab, Return, Cmd+Return, move, copy, delete and comment
lines, for one selection. `NCodeEditorStore.perform` takes several `NCodeSwap`s as one step to undo. A swap's place is
where it is after the ones before it: make them from the last caret to the first, and no place moves.
`NCodeHistory.Step.before` and `.after` hold one range: they become carets.

**1. Several carets** (closes the main part of G16)

- `NCodeCarets` in `Logic/`, pure: ranges with an anchor and a head, one of them the main one; sorted, those that touch
  become one, as `EditorSelection.create` does it. Tests first. `moved(by: swaps)` for all of them.
- The main one is the selection of the text view, as before, so macOS keeps its input methods, Services and
  accessibility. `NCodeEditorText` keeps the others and draws them: carets, selections with the soft corners, and an
  active line for each. Part 22 styles the caret, so draw all of them in one place. They blink together.
- Every way in goes through all of them: `insertText`, Return, Tab, and the `delete...` and `move...` selectors of
  `NSStandardKeyBindingResponding`. For those, put the text view's selection on each caret in turn, let macOS move it,
  and read it back; nobody may hear of it meanwhile (`onselect`, scrolling, drawing). Do not write the word rules anew.
  A delete collects the ranges first and is one `perform`.
- One caret must stay as fast as now: with no others, nothing new runs for a key.
- Input methods and dead keys: words are composed at the main caret, and what is committed goes to the others too, as
  one step together with it.
- Copy joins the ranges with a line end. Paste of as many lines as there are carets gives one to each; else each gets
  all. A copy without a selection takes the whole line, and its paste goes above the line. Read `doPaste`,
  `copiedRange` and `lastLinewiseCopy` in `@codemirror/view`.
- Option+Shift+click adds a caret or takes one away. Option+drag selects a rectangle, by columns and not by letters
  (`rectangularSelection`), when `editorColumnSelection` is on; the pointer is a cross while Option is held. Escape goes
  back to the main one, after the completion list and before the find bar.
- Cmd+D (`selectNextOccurrence` of `@codemirror/search`): the first press takes the word, the next ones add its next
  place, with the same letters and, if a word was taken, whole words only. It goes round at the end.
- Undo brings all carets back. A second pane of the same text keeps its own (`hold`, `letGo`).
- `EditorPlace` of the status bar with several: look at how the web shows it, and do the same.

**2. Commands**: `textCommands.ts` as pure functions beside `NCodeEdits` (duplicate, join, toggle case, sort,
`parseLineTarget`), and `NCodeEdits` for several carets: a line with two of them is changed once.

- Order by UTF-16 units, as JavaScript does. Upper and lower case without a locale; "ß" becomes "SS".
- `NCodeEdits.init` copies the whole text into an array: fine for a command, not for a letter. Keep typing away from it.
- Block comment (Option+Cmd+/, Ctrl+Shift+A) beside the line comment. `NCodeEdits` has the signs of each language.
- The names in `WaitingCommands` for part 21 leave the list and get their action in `CommandRunner`, also
  `viewDetectIndentation`. Go to Line is a prompt of `WindowDialogs`, with its check while typing; it ends with
  `NCodePane.show(middle:)`. Cmd+Option+G opens the same.
- `editorKeyPlan.ts`: custom keys go before the editor's own. The menu's keys and the editor's must not both run.
- What a person cannot do in a read-only text is off in the menu.

**3. Typing aids**: `closeBrackets` of `@codemirror/autocomplete`, rule by rule: a closer only before white space or one
of its `before` signs, typing over a closer only when the editor put it in, Backspace between both, a selection gets
wrapped, quotes, and `'''` where a language has it. The brackets of each language come from its language data. Then
`bracketMatching` (within 10,000 units, also what matches nothing), `indentOnInput`, and drag of selected text, which
macOS does by itself: look that it is one step to undo, also between two panes. Each follows its setting.

**4. Completion**: `wordCompletion.ts` as it is, with the 1500 lines and 400 words. The languages' own words
(keywords, HTML tags and attributes, CSS properties and values, SQL) come as lists in a file that a Bun script writes
from the packages, for the tests and the app. Names of a scope in TypeScript are words of the text already, so leave
them out and say so. The order of the list is `FuzzyMatcher` and `sortOptions` in `@codemirror/autocomplete`: port both,
with a fixture of what the web gives for 30 cases.

- The list is a component of the library, made from what is there (`NMenu`'s rows, `NPopover` if it fits), with its web
  twin as `completionTheme` draws it. It never takes the keyboard. It stays inside the window at its edges.
- It opens 100 ms after a letter; in Markdown and plain text only by Ctrl+Space. Enter and Tab accept, at every caret,
  but not in the first 75 ms after it opened: Return then starts a line, as whoever types did not see the list yet.
- Words are searched away from the main thread, and an old answer is dropped.

**Do not lose a text**: each new way to change it goes through `perform`, or the unsaved mark, the kept texts and the
other pane miss it. Test each with two panes: type, undo, redo, and compare text, colors and carets of both.

**Try it for real** with `local-native serve`, on the messy demo and a file of 20,000 lines: three carets with
`test_click` and `test_type`, an emoji and "é" at each, paste of three lines,
undo, Cmd+D ten times, sort 20,000 lines, Go to Line, completion at the right and the bottom edge, light and dark. Look
at each picture. `trash_paths` and Move to Trash are never used there: it would be the owner's real Trash.

Also try what part 20 could not: Delete and Cmd+/ in a Ruby, a Kotlin and a Dockerfile file.

**Time**: a work over all of a text must not grow with the square of its length. Part 20 found such a one in
`NCodeToken.closers`. Measure sort, Cmd+D and many carets with `Growth` of `CodeSpeedTests`, on two lengths.

**Pushing**: push first, wait until the run is listed, then mark the pull request ready.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the text commands and the word completion as plain functions on text and ranges.
3. Close G16 in the library: several carets first, with one undo step for one key.
4. Build the completion list and Go to Line. Clean stop point: after several carets work; completion can be a second
   session.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `TextCommandsTests`, `WordCompletionTests`, `IndentDetectTests`, `EditorKeyPlanTests`, `NavigationTests` from
  the web tests; in the library, typing, delete, paste and undo with three carets.
- Edge cases tried on the messy demo, each marked checked or not in the results file: An accent typed at several
  carets; Emoji and joined letters at a caret; Paste of as many lines as there are carets; A 4000-line file.
- Every job named under Known facts passes on the PR's last commit.
- G16: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Edit a real file for a few minutes with the usual keys.
- Do not tick README Status: the advisor does after the merge.
