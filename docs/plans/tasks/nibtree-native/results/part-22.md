# Part 22 results: how code looks

## Check list

"Linux" is a test in job H (`NibtreeCode`) or K (the kit). "App" is the native app on the laptop, on the messy demo in
a home of its own, through its MCP server. "Picture" is a scene drawn on the laptop. "macOS" is a test that only a
macOS runner runs, in `CodeLookViewTests`. For the tries in the app its settings file was read again every 0.4 s by a
line of code that is not committed, as there is no settings screen yet.

The font:

- [x] Size 10, 13, 16 and 20; weight 300, 400 and 700; line spacing 1, 1.25, 1.8 and 2.5; ligatures on: pictures. The
  choice of the nearest face was there already, with its tests (`NSampleFont`).
- [x] Zoom In twice, Zoom Out and Word Wrap at line 14,980 of 20,000, in two panes: the same line stays at the top of
  both, and the caret on its line: app. No edit and Undo as before: test `size`, macOS.
- [x] Tabs as wide as the file's own indentation says: pictures; 2, 4 and 8 in an open text: test `tabs`, macOS.
- [x] One step of the size, in a debug build: 0.08 to 0.16 s for 4000 lines, 0.47 to 0.61 s for 20,000, near line
  15,000. A good part is the layout of all lines above the view, without which macOS guesses where a line is.

The marks:

- [x] White space: all, boundary, trailing and selection, tabs and spaces mixed: pictures and app; the rules, also
  with several selections: Linux.
- [x] Indent guides, through blank lines and in the first row of a wrapped line only: pictures, app, Linux.
- [x] The margin line, down to the bottom in a short file: pictures.
- [x] The current line goes away with a selection; the number stays bright: app, Linux.
- [x] Bracket colors by depth, not in strings and comments, a stray `)` in red: pictures. Each bracket of all 25
  samples against the current app's own code: Linux. Differences are under "Not the same".
- [x] The same word as at the caret: app, for one short word; the rules of whole words, selections and 100 in view:
  Linux.
- [x] A line of 10,000 characters, at its end; Arabic text; wrapped lines; two panes; light and dark: app and
  pictures.
- [x] Page Down through 20,000 lines, in a debug build: a drawing takes 0.7 to 2.1 ms with everything on and 0.5 to
  1.2 ms with everything off. The wheel was not tried, as the tools have none.
- [ ] Three carets with the marks for a selection each: Linux only.

The caret:

- [x] Six shapes, each with several carets, with a width of 4 and an extra height of 3 above: app.
- [x] At rest for 6 s: 0.10 s of processor time with "Solid", 0.12 s with "Blink", 0.11 s with "Smooth". Nearly all of
  it is the line that read the settings again. So blinking costs next to nothing; 0 % was not measured without that
  line.
- [ ] How blinking and gliding look: not checked, a screenshot stands still. That each begins with a caret to be seen:
  test `blinking`, macOS.
- [ ] A block on a tab or an emoji, and an input method's window: not checked by hand.

Zoom and the rest:

- [x] Cmd+= and Cmd+- change the size, which was in the settings file a second later; Option+Z wraps: app. Reset Zoom:
  not pressed. A quit right after a step: not tried.
- [ ] The wheel with Cmd and a pinch: not tried by hand. The sizes: Linux. That the text does not take the wheel then:
  test `wheel`, macOS.
- [x] Syntax highlighting off: the text is plain, bracket colors stop, Cmd+/ still puts `//`: app.
- [ ] The memory it saves: not shown. With 4000 and 20,000 lines open the app had 245 MB with colors, 308 MB right
  after they were turned off and 252 MB right after they came back, so those numbers hold what the change itself took.
- [x] The last line goes up to the top: app. That the end of the text is still known: test `pastEnd`, macOS.

For every screen: long and empty lines, non-ASCII text, light and dark, scrolling: app and pictures. A small window
and a change on disk meanwhile: not checked.

## What I saw in the pictures (D21)

- `editor-marks`, light and dark: dots in the middle of each space, arrows across the tabs, guides at every step also
  through blank lines, the margin line down to the bottom, brackets in three colors and the stray one in red, and the
  dots between Arabic words where the gaps are.
- `editor-font`, light: weight 300 at 16 and 20, ligatures joined, rows far apart, a wrapped line with one number.
- The same text at 10 with rows close together, at 20 bold with rows far apart, and bold without colors.
- The carets: a line, a thin line, a see-through block, an outline and two underlines, three points taller above.

Two mistakes were found this way, see "Repaired". The current app's pictures of both scenes, as
Linux draws them, were beside these, dark marks and light font: the same dots, arrows, guides and bracket colors at
the same places. Only its change marks and blame are missing here (parts 33 and 34).

## Done

- `NCodeFont`: size, weight, line spacing and ligatures for the whole program, by `NTypography.use`.
- `NCodeSpaces`, `NCodeGuides`, `NCodeRuler`, `NCodeDepth`, `NCodeDepths` and `NCodeSource.matches`: the rules, pure.
- `NCodeMarks`, `NCodeEditorMarks` and `NCodeEditorSpaces`: one place that draws, only the rows in view.
- `NCodeEditorBracketSetter`: macOS asks it for a color while it draws. The text and its layout stay as they are.
- `NCodeCursor` and `NCodeCaretView`: each caret is a small view over the text whose blink the window server plays.
- `NCodePane.marks`, `cursor`, `onzoom` and `commentLanguage`.
- Kit: `EditorFeatures` (`featurePlan.ts`) and `WheelZoom`. App: `EditorLook` and `EditorZoom`.
- Scenes `editor-marks` and `editor-font`; a scene's `editText` may be a list of lines.

What follows the font settings, as the CSS has it: editors, diffs and merge panes take size, weight, line spacing and
ligatures; a code view takes size and ligatures; the completion list takes the size; patches and code blocks take
none.

## Decisions

- The marks are drawn by the text view itself and not as `NCodeEditorExtension`s, as the Code section asks.
- Bracket colors are given while drawing and not as temporary attributes: nothing has to be kept in step with the
  text.
- The depth of the brackets is kept every 64 lines, and thrown away from the first changed line on.
- `changedFeatures` has no twin: an editor gets all features as one value and does nothing for one that is the same.
- A caret is as high as the letters and no longer as the row, as `coordsAtPos` gives it to the web's.
- `editorHighlightWord` off still marks the text of a selection, as `features.ts` does.

## Repaired

- After Zoom the letters kept rows of the old height under numbers of the new one: macOS lays out rows while it hears
  of the change, so the new height is set before it. Test `size`.
- A tab that began right at a tab stop had no width with some sizes, as the letters before it added up to a hair less.
  Test `tabs`.

## Not the same as the current app

- Brackets: the web gives the end of `#[...]` in Rust and PHP the color of an error, as its beginning has another name
  there; here both have the color of their depth. So has `{/* a comment */}` in `.tsx`, whose end the web leaves out,
  with what follows on that page. `#define`, `${{` in YAML, `{$name}` in PHP and a script that is a template have
  colors here and none there.
- For Kotlin, C#, Swift, Ruby, Shell, TOML and Dockerfile the web looks 10,000 characters up; here all of the text
  counts.
- With more than 100 same words in one very long line nothing is marked, also when few of them are in view.
- A pinch counts 100 for the double size, a guess at what a web view gets.
- With ligatures, `//` beside Arabic text stands without its space, which goes to its other side. Not on the web.

## Left

- Code in Markdown previews keeps its size (part 54).
- Folding, sticky scroll and the minimap (part 23). Marks in diffs and merge panes: `EditorLook` takes their kind
  already.

## By hand

- Switch each setting in the settings file, start the app and look.
- Watch each way to blink, and gliding, for a moment.
- `mouseWheelZoom` on: Cmd with the wheel, and a pinch. Then quit at once and start again: the size is there.
- Write "é" with Option+E and a word with an input method: its window is at the caret.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52077145290 | first of the PR | H | did not build: a closure in `NCodeGuides` |
| 52077145306 | first of the PR | F, W | passed |
| 52078120926 | scenes | K | passed |
| 52078988040 | `85180e1e` | K, H, S | passed, with every bracket of the samples |
| 52078988061 | `85180e1e` | F, W | two scenes and one sample against the line standard, repaired |
| 52078120926 | scenes | H | 11 samples with other bracket colors, repaired or listed above |
