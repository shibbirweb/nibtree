# Part 22: How code looks

## Goal

White space marks, indent guides, bracket colors, rulers, font and weight, wrapping, zoom with the wheel, caret styles
and the active line.

Features begun or continued, not finished: `code-appearance` (until part 23).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-21.md`.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`.
- `src/lib/editor/whitespace.ts`, `indentGuides.ts`, `bracketColors.ts`, `bracketDepth.ts`, `ruler.ts`,
  `activeLine.ts`, `wheelZoom.ts`, `wordWrap.ts`, `featurePlan.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The first try's memory spikes in the web view came from overlays as tall as the text; here each mark is drawn only
  for the rows in view.
- Components it is made of: `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-27, while part 21 ran: it changes the caret and the text view, so read its results and those files again.
**Order**: the font (1), one place that draws (2), the marks (3), the caret (4), zoom and the rest (5). After 3 is a
clean stop: if the session is over half full there, end with everything pushed and name what is left.

Three settings were in no part's file; they belong here: `syntaxHighlighting`, `editorHighlightWord` and
`editorScrollPastEnd`. The minimap, folding and sticky scroll are part 23.

**What part 21 learned** (it needed six macOS runs; read "CI runs" in its results):

- A view test shows its text as the app does: an `NCodePane` with a frame, in a window. Alone, a text view has an
  endless `visibleRect` (an `Int` of it stops the app) and grows as tall as its text.
- A test never waits by the clock or by a count of short waits; it waits for a state, and says what was there if it did
  not come.
- Scrollers are overlay ones, or a text may not scroll where bars take room. New scroll views too.
- A new component or prop needs a story, scenarios for every value, and its reads in the `case` of `Parity/Groups`.
  `checkedScenarios` says so without a Mac: call it in a small script before the push.
- Lists of files are sorted: Linux gives them in any order.
- Keep the pull request a draft until every Linux and Windows job is green, so no Mac runs for a mistake that they find.
- All carets are drawn in `NCodeEditorCaretPaint`, with a timer that part 4 below replaces; the completion list, the
  matching brackets and the find for a caret's place (`caretBox`) follow the font's size too.

**1. The font.** Only the family follows the settings today (`SharedLook`, `NTypography.use`). Size, weight, line
spacing and ligatures are fixed: `NCodePage.font` and `advance`, `NCodeEditorLook.numberFont`, `lineHeight` and `line`,
`NCodeEditorStore.paragraph` (a `static let`, with a tab of 4) and the `line` that `NCodeEditorSetter` keeps.

- Make it one value, set beside the family for the whole program. Its default is what is there now, so no picture of a
  component changes. `grep` the uses of the names above: diffs, merge panes, patches and code blocks read them too.
  Which of these follow the size, the weight and the line spacing on the web is in the CSS (`--code-size`,
  `--code-weight`, `--code-line-height`): follow it for each, and write the list in the results.
- The weight is any hundred from 100 to 900; bold is 200 more. Take the nearest face the family has, by the CSS rule
  (below 400 first lighter, above 500 first heavier), or the exact point of a variable font's axis. CI has no JetBrains
  Mono, so test the choice with made-up lists of faces, and look at 300 and 700 here.
- Ligatures: `liga` and `calt`, off without the setting. Every character stays as wide.
- A tab is as wide as the file's own indentation says (`IndentStyle`), not 4. It is one width for a text and all its
  panes; the status bar already names it.
- A change reaches every open pane at once: the line at the top and the caret stay, and nothing goes into the undo
  history or marks a file as unsaved. A text in two panes is painted once, not twice.
- Measure one step of the size on 4000 and on 20,000 lines, and write the times. Do not lay out the whole text for it.

**2. One place that draws.** A list of small pure values (rectangles, lines, dots, each with its color), made from the
lines in view and drawn by `NCodeEditorText`. The part of the row that is out of view to the left and right is cut off
too: a line of 10,000 characters makes no 10,000 dots. From back to front, as on the web: background, active line,
selection, letters, white space, guides, margin line, carets. What a setting has off costs nothing: not one call.
The names `NCodeEditorExtension` and `onready` stay for the app's own additions; the marks need no such thing.

`featurePlan.ts` becomes a pure file of the Kit with its table and tests, for the file editor, diffs and merge panes.
Those two get their marks in the parts that build them, so the drawing must not know a file editor.

**3. The marks**, sizes and colors from `guideThemes.ts`:

- White space: `whitespaceRuns` and `clipRuns`, with every selection of part 21's carets. A dot is in the middle of
  each space, a tab is a thin line with an arrow head. Do not use `showsInvisibles` of the layout manager.
- Indent guides: `guideLevels` and `guideRuns` as they are. A wrapped line has them in its first row only. A blank line
  looks at most 200 lines up and down.
- Margin line: at `column` times the width of a character, down to the bottom of the view also in a short file.
- Active line: only while nothing is selected at any caret, and never in a read-only text (`activeLine.ts`, and "The
  current line" of the developer page). Look what the editor does now, it may draw it always.
- Bracket colors: brackets in strings, comments and patterns have none, a closer that nothing opened has the color of an
  error. The web asks its syntax tree; here take the kind of each letter from what `NibtreeCode` already read, or let it
  give the brackets with the colors, and no second reader. A typed "{" changes the depth of all that follows: color
  only what is in view (temporary attributes of each layout manager, set outside of drawing), and keep the depth at the
  start of every so many lines, thrown away from the first changed line on. No whole text for a letter.
  To know that they are right, let the script behind `ui:swift:inks` write the web's levels for the samples too, and
  compare each bracket, as the colors are compared. Name every difference that stays.
- The same word: `editorHighlightWord` is `highlightSelectionMatches` with the options in `features.ts`. Read its rules
  in `@codemirror/search` (whole words, at least so many letters, at most 100 in view); only the lines in view.
- Matching brackets are part 21's. Both together must look as on the web.

**4. The caret**, `cursorStyle.ts` and `developer/How-the-Cursor-Works.md`: six shapes, the width, the extra height,
five ways to blink, gliding. Part 21 draws all carets in one place: style them there, the main one like the others.

- Blinking and gliding are animations of Core Animation layers and no timer that draws the text again. It takes no
  processor time while the app is in the background, and stops without the keyboard. Measure: an open editor at rest
  stays at 0 %.
- Each move and each letter starts the blink anew, with the caret visible.
- A block is as wide as a character, also on a tab, an emoji or the end of a line, and lets the letter show through.
- While words are composed (dead keys, Japanese) macOS places its window by the caret: `firstRect` stays right.
- Pictures need a caret that stands still: scenes use "Solid". Do not make the app behave differently for CI otherwise.

**5. Zoom and the rest**

- `WheelZoom` as it is, with its tests. `scrollWheel` with Ctrl or Cmd over an editor, when `mouseWheelZoom` is on; the
  text does not scroll then. A pinch is `magnify` on macOS and goes the same way. With the setting off, nothing of it.
- The settings file is not written for each step of a wheel: look how `SettingsStore` saves, and that the last size is
  there after a quit right after it.
- Zoom In, Zoom Out and Reset Zoom are there (`CommandRunner`), but they had nothing to act on. Try them.
- Word wrap is there: Option+Z, the menu and the setting, the top line stays, in each pane.
- `syntaxHighlighting` off: the text is plain, nothing is read or kept for its colors, bracket colors stop, and Cmd+/
  still knows the signs of the language. Measure the memory with a file of 4000 lines, on and off.
- `editorScrollPastEnd`: the last line can go up to the top, as `scrollPastEnd` of `@codemirror/view` has it. The place
  an editor remembers and `isAtEnd` must not mix this room up with text.

The settings have no dialog yet. For the tries, write the settings file of the test copy, which the app reads again by
itself; or the tool for settings, if part 61 made one.

**Speed is part of this**: scroll a file of 20,000 lines with everything on and compare with everything off. A work
over all of a text must not grow with the square of its length: use `Growth` of `CodeSpeedTests`.

**Try it for real** with `local-native serve`, on the messy demo: every setting on and off in an open file with two
panes; tabs and spaces mixed; a wrapped line; a line of 10,000 characters; Arabic text (the marks sit where the letters
are drawn); size 10 and 20; line spacing 1 and 2.5; three carets of each shape; light and dark. Look at each picture.
`trash_paths` and Move to Trash are never used there: it would be the owner's real Trash.

**Pushing**: push first, wait until the run is listed, then mark the pull request ready.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port which feature is on for which file (`featurePlan`).
3. Draw the marks in the library as `NCodeEditorExtension`s, one file each, only for the visible rows.
4. Add the scene `editor-marks`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `WhitespaceTests`, `IndentGuidesTests`, `BracketColorsTests`, `BracketDepthTests`, `RulerTests`,
  `ActiveLineTests`, `WheelZoomTests`, `FeaturePlanTests` from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Tabs and spaces mixed; Wrapped
  lines; A line of 10,000 characters; Right to left text.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Switch each setting in the file and look.
- Do not tick README Status: the advisor does after the merge.
