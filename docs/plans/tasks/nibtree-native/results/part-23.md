# Part 23 results: folding, sticky scroll, minimap and marks on the scroll bar

All five pieces of the Code section are there: rows, folding, sticky scroll, minimap and marks.

## Check list

"Linux" is a test in job H (`NibtreeCode`) or K (the kit). "App" is the native app on the laptop, on the messy demo in
a home of its own, through its MCP server. "Picture" is a scene drawn on the laptop. "macOS" is a test that only a
macOS runner runs, in `CodeFoldsViewTests`; run 52089915850 passed them, all but `end`, which came after it.

Folding:

- [x] What folds, and where it ends, in all 25 samples against the current app's own code: Linux. The lines that
  differ are under "Not the same".
- [x] A click on a closed arrow opens its block: app. Closed arrows always show: pictures.
- [ ] An open arrow while the pointer is over the gutter, and its color under the pointer: not checked, the tools do
  not move the pointer without a click.
- [ ] A click on the sign "…" opens the fold: not checked by hand.
- [x] Typing above a fold and behind it, and Undo to the exact text: app. An edit in it by the other pane: macOS.
- [x] Arrows go over a fold; a caret in a block that is folded goes to where it begins: app.
- [x] Go to Line to a line in a fold opens it, and only it: app.
- [ ] Cmd+D to a word in a fold: not checked. It goes the way Go to Line does.
- [x] Expand, Collapse, Expand All and Collapse All from the menu: app. [ ] Their keys: not pressed.
- [x] Two panes with different folds; word wrap; a fold at the very end of the file: app, seen in pictures.
- [x] Folds in folds, and `} else {` behind a fold, which folds too and stays in the row: app.
- [x] 14 rounds of 12 random edits with folds, wrap and zoom in between, on two files, one with Arabic text: Undo and
  Redo of everything gave the exact text. Each drawing looked whether macOS had every row in view where the numbers
  have it, by code that is not committed: never a difference.
- [x] A file without a grammar has no arrows: Linux. A file without indentation: Linux, for sticky scroll.

Sticky scroll:

- [x] Up to five lines, a signature over several lines by its name, Arabic text below: app and pictures.
- [x] A click on the third pinned line goes to it, with the two above it still pinned: app.
- [x] The caret stays below the pinned lines after Page Down: app.
- [ ] Scrolled sideways: not checked.

Minimap:

- [x] On and off from the View menu; a click puts its line in the middle; a drag of the slider: app.
- [ ] The wheel over it, and a drag that leaves it: not checked, the tools have no wheel.

Marks on the scroll bar:

- [x] A color for each kind, more room for a conflict: picture, dark. The places and joined ticks: Linux.
- [ ] A click on a tick and its tooltip: not checked by hand.

For every screen: a long file, a small pane beside another one, light and dark, non-ASCII text: app and pictures. A
change on disk meanwhile and VoiceOver: not checked. The labels of the arrows: test `voice`, macOS.

## Speed and memory

In a debug build, each number with about 60 ms of the command line tool in it.

| What | Time |
|---|---|
| Collapse All, 2000 blocks in 20,000 lines | 154 ms |
| Expand All after it | 43 ms |
| Five letters at the start, with 2000 folds | 722 ms |
| The same without folds | 700 ms |
| Ten times Page Down | 1325 ms |

At rest for 6 s the app took 0.01 s of processor time. The whole app had 278 MB with 4000 lines open and no minimap,
342 MB with it and 332 MB after it was off again, so about 10 MB are the minimap's and the rest is what macOS keeps of
the drawing. Scrolling fast with the wheel, everything on beside everything off: not measured. That a work over the
whole text grows with its length: test `folds` of `CodeSpeedTests`, Linux.

## What I saw in the pictures (D21)

- `editor-folds`, light: `add(item: string) {…}` in line 4 with the next number 12, `) {…}` in line 16 with 82 after
  it, both arrows closed, the brackets in their colors on both sides of the sign.
- `editor-overlays`, light: lines 1, 13, 17 and 18 pinned over line 21, with a line under them and no guides. Dark: the
  minimap with the slider where the view is, and beside it green, blue, two reds and yellow.
- `editor-folds`, dark: the same as light, with the sign in dark blue.
- Beside the current app's pictures, as job S draws them: the same rows, numbers, arrows, minimap, slider and strip at
  the same places, with the room of the change bars. The sign "…" differs, see below. The current app pinned two lines
  in `editor-overlays` and this one four: the scene stood right at the edge of a row, where a fraction says which line
  is the first. It scrolls half a row more now, and both pin the same four lines over the same rows.

## Done

- `NCodeRows` and `NCodeFolds`: which lines share a row, and what is hidden. Every place that took a line for a row asks
  them.
- `NCodeBlocks`, `NCodeFolding`: what can fold, read line by line with what is open kept every 64 lines.
- `NCodeEditorSetter` gives hidden letters no glyph, `NCodeEditorTypesetter` tells macOS where such a row ends, and
  `NCodeEditorLayoutManager` lays out whole rows after a change.
- `NCodeSticky`, `NCodeMap`, `NCodeTick` with the web's tests; `NCodePinnedView`, `NCodeMapView`, `NCodeTickStrip`.
- `NCodeMarks.hasFoldArrows`, `hasStickyScroll`, `hasMinimap`, `hasMarkStrip`, and `NCodePane.lineMarks` for parts 24
  and 33. The room for part 33's bars is there: 5 points between the numbers and the arrows.
- The six commands left `WaitingCommands`. A scene can fold, scroll and mark lines: `showCode` in `ci.md`.

## Repaired

- macOS took the first letter behind a fold for the end of the line: `}` was not drawn, and every other row was one too
  low.
- With two folds in one row the second one drew over the first: macOS lays out again from the line that changed, which
  was in the middle of a row.
- "invalid glyph index" in the log of macOS, always in pairs, found by the advisor. After an edit the editor asked for
  the row of the caret to show it below the pinned lines, also at the very end of the text, where no letter is: with
  wrapped lines it got an empty box, and the view could have gone to the top. It asks for the caret's own box now. Test
  `end`, macOS.
- The other one of the pair: macOS set the selection near the end of a text whose lines above were not laid out, and
  laid out the last line first. Expand All and a change of the whole text leave such gaps. All lines above a selection
  are laid out before it is set now, and during a change, when that cannot be, macOS does not place its own caret,
  which nobody sees. No test: only macOS' log shows it.
- The minimap painted its colors in another order each time, so pixels where two of them touch flickered.

## Decisions

- An edit in a fold opens it only in the pane that made it. In the other pane the fold stays, as on the web.
- Folds are not kept when a tab sleeps, or goes to another group: the current app does not keep them either.
- The caret goes below the pinned lines, as the plan asks. The current app has no such rule.
- The minimap, the pinned lines and the strip take the first click in a window behind others, as a scroll bar does.
- A mark of a find is yellow, as the current app has none there; part 24 may change it.

## Not the same as the current app

- Folds: names in `{ }` of parameters, `match` in PHP and Python have an arrow only here. Broken code, `? ` and nested
  `- ` in YAML, tags around PHP and `:` blocks of PHP (`if (x):`) differ too. In Svelte the web takes the `>` of `=>`
  in a tag for its end; here such a tag is read right.
- The sign "…" has the look that the tokens and `foldGutterTheme` ask for. In the current app CodeMirror's own gray wins
  over them, a white box in the dark themes. It is in `library-gaps.md` as a likely web bug.
- An open arrow comes at once, not within 120 ms.
- In Python, lines pinned by sticky scroll come from the indentation.

## By hand

- Move the pointer over the numbers, and press an open arrow. Click the sign "…".
- Option+Cmd+[ and ], Ctrl+Option+[ and ].
- Scroll the long file with everything on, with the wheel also over the minimap and the pinned lines.
- VoiceOver on the arrows.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52085213744 | `e3e01f3b` and after | H | six differences from the web, repaired or listed |
| 52086235994 | sticky scroll, minimap | K, H | passed |
| 52086236008 | sticky scroll, minimap | F, W | passed |
| 52087149538 | `a93e9675` | K, H, S | passed |
| 52087149544 | `a93e9675` | F, W | passed |
| 52088767301 | `e074ce3f` | K, H, S | passed |
| 52089915850 | `e074ce3f` | A, L, macOS | passed, with the view tests |

The run of the last commit is on the pull request.
