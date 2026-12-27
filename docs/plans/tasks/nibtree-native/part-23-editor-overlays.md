# Part 23: Folding, sticky scroll, minimap and marks on the scroll bar

## Goal

The pieces around the text that help in long files.

Features finished here: `code-appearance`, `code-editing`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-22.md`.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`,
  `usage/Editing-Code.md`, `developer/How-Editing-Code-Works.md`.
- `src/lib/editor/stickyScroll.ts`, `stickyScope.ts`, `minimap.ts`, `minimapModel.ts`, `scrollMarkers.ts`,
  `features.ts` (folding).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NCodeEditor`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-27, while part 21 ran, and once more after part 22. Read the results of both, and the text view's files.
**Order**: rows (1), folding (2), sticky scroll (3), minimap (4), marks on the scroll bar (5). After 2 is a clean stop:
if the session is over half full there, end with everything pushed and name what is left.

**What parts 21 and 22 left here**: `rowLine` is the height of a row now, and the places that take a line for a row are
`lineBox`, `layOut(downTo:)`, `lines(from:to:)`, `fill` with `pastEnd` and `textEnd`, `seenLines` and `rows(in:)` of
`NCodeEditorMarks`, `NCodeCaretView`s, the numbers, and `movePage`. `marksChanged` changes the layout manager's delegate
(`NCodeEditorSetter`, or the one with bracket colors), so what hides letters belongs into the first of them.
`EditorFeatures` has the settings of this part already, and `EditorLook` hands them over. "What part 21 learned" in part
22's file is for this part too: view tests in a window, no waiting by the clock, overlay scrollers, a draft until Linux
and Windows are green, `checkedScenarios` before a push. `NIBTREE_TRY='{"editorMinimap":true}' local-native serve ...`
starts the test copy with settings.

**1. Rows are no longer lines.** Without word wrap the editor takes the place of line n for n times the height of a row:
`lineBox`, `layOut(through:)`, `fill`, `units(in:)` of the carets, `lines(from:to:)` of the numbers, the place an
editor remembers, and what part 22 draws. A fold breaks all of these at once, and a mistake shows as text that is
drawn at one place and clicked at another. So first give the pane one pure value, `NCodeRows` in `NibtreeCode`: the
folded ranges in, and out of it the row of a line, the line of a row, the count of rows, and whether a line is hidden,
each by a binary search over the folds. Tests first, with none, one, touching and nested folds. Then let all of the
places above ask it, and see that every picture and test is as before while there is no fold.

**2. Folding** (`foldGutter` and the fold commands of `@codemirror/language`), in the file editor only.

- Folds belong to a pane, not to the text: two panes of a file fold on their own. They move with every change
  (`NCodeChanges.moved`), also with the other pane's. An edit inside a fold, or one that touches its end, opens it, as
  CodeMirror does. They stay when a tab sleeps or goes to another group, if the web keeps them: look.
- What can fold: the web asks the syntax tree. Here take brackets in code over more than one line (the inks tell
  strings and comments; `NCodeSource` and `NCodeBrackets` of part 21 have the walk), indentation for Python and YAML,
  headings for Markdown, tags for HTML, XML and Svelte. Find only what is in view: the arrow of a line asks for its
  own line. Expand All and Collapse All may look at the whole text once, away from typing. Let a Bun script write what
  the web folds in the samples, as `ui:swift:inks` does for colors, and compare; name every difference that stays.
- Hidden text stays in the text: copy, save, find and undo see it. Hide it with the layout manager's own means (no
  glyphs for the hidden units, by the delegate's `shouldGenerateGlyphs`), never by taking it out of the storage. The
  first line shows the mark of the web behind it ("…"), which opens the fold on a click.
- A caret never stands in hidden text: arrows, words, Page Down and a click go over it, with several carets too. What
  goes to a place in there opens it first: Go to Line, a find, Cmd+D, undo, an open file at a line (`show(middle:)`).
- The arrows are beside the line numbers. An open one shows while the pointer is over the gutter, a closed one always.
- The four commands leave `WaitingCommands`, with their keys; they need the keyboard in the editor, not a text that can
  be typed in. With `editorFoldGutter` off there are no arrows; look whether the commands still fold on the web.
- `syntaxHighlighting` off: no arrows.

**3. Sticky scroll**: `stickyScope.ts` as it is, with its tests. `scopeSource` picks the rule: headings for Markdown,
the folds of 2 for a language with a grammar on the web, indentation for the others and without highlighting. It is
looked up only when the line at the top or below changes, never for a scroll within a line. A view of its own over the
text, drawn with the lines' letters and colors, at most 400 units of each; it scrolls sideways with the text, has the
number of its line, and a click goes to that line, under the pinned ones that stay. A hidden line under it is not
clicked by mistake: the view takes its clicks. `scrollRangeToVisible` must leave the caret below it, as the web does.

**4. Minimap**: `minimapModel.ts` as it is, with its tests; the file editor only, off by default. One bitmap holds the
lines in view and 100 more on both sides, 2 points for a line and 0.6 for a character. A scroll moves the bitmap and
the slider and paints nothing until the painted lines are left; an edit paints at most every 150 ms. Colors come from
the inks that are there. Off, nothing of it exists. The wheel over it scrolls the text; a click puts its line in the
middle; a drag follows the pointer, also outside of it. Measure the memory with a file of 4000 lines, on and off.

**5. Marks on the scroll bar**: `layoutTicks`, `renderTicks` and `jumpToLine` for the file editor. Marks are given from
outside as ranges of lines with a kind (added, modified, deleted, conflict, find), and parts 24 and 33 feed them. Here
a story and a scene give made-up ones. They move with edits until new ones come. The bars in the gutter
(`changeGutter`) are part 33's: leave room for them between the numbers and the arrows. Ticks count rows, so a fold
moves them. The strip is a thin view beside the scroll bar, with the tooltip of each tick; the diff and merge panes have
strips of their own already (`NDiffPaneView`, `NMergePaneView`): use what they have instead of a second one.

**Accessibility**: the arrows say "Fold" or "Unfold" and their line; sticky lines, minimap and strip are hidden from it,
as on the web.

**Speed**: the long file (4000 lines) scrolled fast with everything on, beside everything off; typing at its start
with a hundred folds; Collapse All in 20,000 lines. A work over all of the text must not grow with the square of its
length (`Growth` of `CodeSpeedTests`), and at rest the app takes no processor time.

**Try it for real** with `local-native serve`, on the messy demo: fold, then type above, in and below it; undo; the
random edits of part 21 (`stress21.py`; /private/tmp/claude-501/s/272244064258/scratchpad/stress22.py is newer: FILE
FIRST LAST) with folds in between, where undo and redo must give the exact text; two panes with different folds; a
fold with word wrap on; a fold at the very end of the file; folds in folds; a file without indentation; Arabic text.
Look at each picture, light and dark. `trash_paths` and Move to Trash are never used there: it would be the owner's
real Trash.

**Pushing**: push first, wait until the run is listed, then mark the pull request ready.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Folding in the library: ranges by brackets and indentation, the arrows in the gutter, the row that stands for a
   fold.
3. Sticky scroll and the minimap as extensions.
4. Marks on the scroll bar for finds, changes and conflicts, with the sources later parts feed. Add the scene
   `editor-overlays`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `StickyScopeTests`, `MinimapModelTests`, `ScrollMarkersTests` from the web tests; folding: a fold survives an
  edit above it, a find opens it.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A 4000-line file scrolled fast;
  Folds inside folds; A file with no indentation.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Scroll the long file with everything on.
- Do not tick README Status: the advisor does after the merge.
