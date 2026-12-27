# Part 24: Find and replace in a file

## Goal

The find bar in every editor: case, word and pattern, count, next and previous, replace one and all, select all
matches.

Features begun or continued, not finished: `find-replace` (until part 26).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-23.md`.
- What it must do, in `docs/wiki/`: `usage/Find-and-Replace.md`, `developer/How-Find-and-Replace-Works.md`.
- `src/lib/editor/findPanel.svelte.ts`, `findModel.ts`, `FindBar.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The page searches with JavaScript patterns; Swift has its own. The differences (lookbehind, named groups, `$1`) need
  a test each.
- Components it is made of: `NFindBar`, `NFloatingFindBar`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready;
  after the merge, everything (milestone 3).

## Code

Read 2026-12-27, while part 21 ran. Parts 21 to 23 change the text view, so read their results first.
**Order**: the search (1), the bar (2), marks (3), replace (4), the commands without the bar (5).

**1. The search**, pure and tested on Linux: `NCodeFind` in `NibtreeCode`, beside the carets.

- Read `SearchCursor`, `RegExpCursor` and `QueryType` of `@codemirror/search` first; what they do is not what one
  would guess. A plain search compares after `normalize("NFKD")`, and lower case without "match case", so "é" is found
  in both of its spellings. A pattern runs line by line, so `^` and `$` are the ends of a line, unless the pattern can
  match a line end (their `multiline` rule); then it runs over the text. An empty match is none. Whole words use the
  word signs of the language, which `NCodeWords` has.
- Patterns: `NSRegularExpression` with a small translation in front, as it works in UTF-16 units and is there on Linux
  too. A Bun script writes what JavaScript finds for some 60 patterns over a few texts into a fixture, and the tests
  compare: `\d`, `\w`, `\s` and `\b` (ASCII in JavaScript), `(?<name>)` and `\k<name>`, lookbehind of any length,
  `\u{1F333}`, `\p{L}`, `[^]`, `$` before a last line end, "ß" and "İ" without case, an emoji under `.`, a lone
  surrogate. What cannot be translated says "Invalid regex" and its reason; it never finds something else in silence.
  Name what is left.
- The words of an error need not be the web's.
- A bad pattern such as `(a+)+$` must not hang the app: search away from the main thread, stop when the query or the
  text is another one (`NSRegularExpression` asks between steps with `.reportProgress`), and give up after 2 seconds
  with "Too slow" in the counter. The first match after the caret is looked for first, the count after it.
- The caps are the web's: count to 10,000, select to 1,000. Put the script's fixture into `scripts/ciAreas.ts`.

**2. The bar**: `NFindBar` over the text of its pane, above it and not on it, as the web's panel: the text moves down by
its height and its first line in view stays. `NFindBarControl` has `focus`. One bar for each pane; it stays with the
pane while its tab sleeps, if the web's does: look.

- `openFind`, `closeFind`, `apply` and `keydown` of `findPanel.svelte.ts`, rule by rule: what a selection seeds, the
  jump while typing from where the caret was (the anchor), Cmd+F in the bar, Escape, Tab between the fields, Option+C,
  W and X by the place of the key, Cmd+G from the fields. Keys in a field while an input method composes are its own.
- Escape in the text: first the completion list, then several carets, then the bar.
- The counter has words (`counterView`) and is counted anew after an edit, for a long text after a pause. Keep the last
  ones until then, or it flickers.
- A match in a fold opens it. The match goes to the middle only when it is out of view, and never under the bar or
  the lines of sticky scroll.

**3. Marks**: every match in view and the selected one, with the web's two colors, behind the letters, in the one place
that draws (part 22); only for the lines in view, with 10,000 matches too. Ticks on the scroll bar are of the kind
"find" from part 23, if the web shows any there: look before you add them.

**4. Replace**. This changes a person's text, so go through it line by line.

- Everything is one `perform`: Replace All with 10,000 places is one step to undo, and undo gives the exact text, in
  both panes. The carets stay where the web leaves them.
- What is replaced is what is there now: search the text again at that moment, never use places from a count that is
  older than the last edit.
- In a pattern `$1`, `$&`, `$$`, `$<name>`, `\n` and `\t` mean what `RegExpQuery.getReplacement` makes of them, also for
  a group that took part in nothing, and `$10` with fewer groups. Without a pattern the words are put in as they are.
  Fixture from JavaScript, as above.
- Replace puts in the selected match and goes on; when no match is selected it only goes to the next one. Exclude keeps
  its places through edits, until the search changes or the bar closes; Replace All leaves them.
- In a text that cannot be typed in there is no Replace row, no key and no menu item that replaces.
- Line ends: a "\r" never comes into the text (`NCodeLines.normalized`).

**From part 23**, merged 2026-12-27: `select(_:)` opens the folds its carets are in, and `showCaret` puts a row below
the pinned lines, so go to a match through these two. Whatever draws or measures a place asks `rows(in:)`,
`caretBox(at:)` and `folds`, never a line's number times a height. Opened folds stay open after the search.
`NCodePane.lineMarks` takes all marks at once: keep room for those of part 33 beside yours. The current app shows no
ticks for a find, says part 23. Ask macOS for no letter behind the last one: at the end of the text `row(at:)` gives
an empty box.

**5. Without the bar**: Find Next and Previous with the last search, Select All Occurrences of a selection or a word
(`occurrenceRanges`), and the two notices "Too many ...". The five commands leave `WaitingCommands`. Cmd+Shift+L is
`selectSelectionMatches`. Texts of buttons and tooltips are those of `FindBar.svelte`, with the keys people have now.

**Speed**: typing in the find field over 20,000 lines stays smooth; Replace All of 10,000 places in 20,000 lines takes
under a second. Nothing grows with the square of the length (`Growth` of `CodeSpeedTests`).

**Try it for real** with `local-native serve`, on the messy demo: each pattern of the fixture's kind once; Replace
All, undo, redo, save, and compare the bytes of the file with what a small script makes of it; the same in two panes
with folds; Exclude, then type above it; a bad and a slow pattern; a change on disk while the bar is open; a narrow
pane; light and dark. Look at each picture. The random edits of `/Users/shibbir/prefetch/git-merger/tools/stress23.py`
(it folds too) with replaces in between must give the exact text back, and from a fresh `serve` the app's log has 0
lines with "invalid glyph". `trash_paths` and Move to Trash are never used there: it would be the owner's real Trash.

**The end of milestone 3**: read `milestones.md` and write for each of its lines whether it is true in the app of the
last macOS run. The advisor asks the owner about `develop` after that; do not merge anything there.

**Pushing**: push first, wait until the run is listed, then mark the pull request ready.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the find model, with patterns that behave like the current app's.
3. Build the bar over the editor, with its marks in the text and on the scroll bar.
4. Add the scene `editor-find`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `FindModelTests` from the web tests, and the pattern differences.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A pattern that matches nothing
  at every place; A bad pattern; 10,000 matches; Replace all is one undo step.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.
- The milestone's lines in `milestones.md` are true for the artifact, whose run id is written there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): See `milestones.md`, milestone 3.
- Do not tick README Status: the advisor does after the merge.
