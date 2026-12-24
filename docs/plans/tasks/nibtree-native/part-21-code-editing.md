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

To be written just before this part starts.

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
