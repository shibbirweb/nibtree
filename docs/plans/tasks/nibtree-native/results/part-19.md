# Part 19 results: blank editors, places in long files, and code colors for seven languages

## Check list

"Linux" is a test of `NibtreeCode` in job H, against what the current app colors in the same sample. "Library" is a test
of `ui/swift`, "window" one of `native/App`, "scene" a picture of the native app: these three run on macOS only. They
ran on `45f60cb8` (run 52009636803): 798 of 798 library tests and 71 of 71 window tests passed, and the advisor looked
at the pictures and found them right. After it only the lines of six match scenarios were changed.

The editor area and long files:

- [x] The editors are drawn: scenes, looked at by the advisor, and window tests, macOS.
- [x] After a jump the line that is drawn at the top is the one that was asked for: library, macOS, from a picture.
- [x] It is still that line after the colors came, and after lines came above it: library, macOS.
- [x] A long line that wraps leaves the ones under it at their places: library, macOS.
- [x] A file of 4000 lines opens in 0.08 s and one of 14,000 in 0.26 s, a key takes 2 and 4 ms: library, macOS,
  printed.
- [ ] Whether that is as fast as in part 17: its results have no number to compare with.

Colors:

- [x] A file of each of the seven languages, and of the nine there were, has the current app's colors unit by unit, but
  for 4 lines of broken code (below): Linux.
- [x] A string or a comment that never ends colors to where the web does: Linux, the end of each sample. In Java and C++
  one line of each is among the 4.
- [x] Broken code keeps the editor going: Linux, each sample cut at every place, and random pieces of all languages.
- [x] Brackets in brackets, 3000 deep: Linux.
- [x] 20,000 lines take three to six times as long as 5000, 0.3 s at most: Linux.
- [ ] A long file is colored away from the main thread: as before, in `NCodeEditorStore`; not tried again.
- [ ] Typing in the middle of a comment block; Cmd+/ in the new languages: not tried.
- [x] The match scenario `code-editor-yaml`: 100%, job L, macOS.
- [ ] The other six, `-php`, `-sql`, `-go`, `-java`, `-xml` and `-cpp`: 0% in that run, as the sizes differed. Their
  long lines gave the web a scroll bar under the text, which the native editor has no room for (G40). The lines are
  broken now, 62 letters at most; the match has not run on them yet.
- [ ] Non-ASCII text: `größe` and `日本` are in the samples (Linux); an editor with them was not looked at.

## The blank editor area

Part 18 was merged with it: every picture showed an empty editor area, tabs too. Its tests did not see it, as they asked
for widths only.

`NSplitGrid` tells the stack it is in that it grows. `onGeometryChange` around it hides that. The app shell then offered
no height, and the grid took none (printed: 1034 x 0 points). With only that modifier taken out the grid had 1034 x 808,
and the picture was right. `nibtreeMeasured` in the library measures from behind the view instead. Two tests ask for
the height now.

## Places in long files

Run 51999552751 measured six ways, for 500, 4000 and 14,000 lines, with and without colors, and what a picture of the
view shows. All times are of a debug build on GitHub.

| Way | Places | Drawn | 4000 lines | 14,000 lines |
|---|---|---|---|---|
| No gaps (part 18) | rows right, but the text view moved up by its height | nothing, or the end | 1.1 to 1.6 s | 11 s |
| Gaps (part 17) | right after a jump, guesses after colors or an edit | a line too low | 0.01 s | 0.03 s |
| Each row put at its place, with gaps | right | nothing: macOS moves the rows after a gap | 0.01 s | 0.01 s |
| Each row put at its place, no gaps | as part 18 | nothing | 1.1 s | not measured |
| Gaps, then all laid out at once | right | right after a jump, not after an edit | 0.01 + 0.05 s | not measured |

The last one is slow only for what it lays out, so that is what stays: gaps are allowed, but everything from the start
down to what is drawn, scrolled to or asked for is laid out first (`layOut`), again after each edit and new colors. The
places of rows that do not wrap are worked out by their number. After new colors each view goes back to its line.
Why the text view moves without gaps was not looked for. On macOS the drawn line is right with it in every test.

A jump to the end of a very long file lays out all of it, once: about 0.2 s for 14,000 lines by the numbers above.

## Done

- `NibtreeCode`, a target without macOS in it, with its tests: `NCodeLanguage`, the inks, and every highlighter. Linux
  builds only these two. `NibtreeUI` hands it on with `@_exported import`, so apps still write `import NibtreeUI`; a
  typealias would be a second name, unclear where both are imported.
- `ui/swift/scripts/code-inks.ts` (`bun run ui:swift:inks`) and 18 samples. Job H writes the inks again, tests against
  them, and fails when the committed ones are old. They are in its artifact `code-inks`.
- PHP in its page of HTML, YAML, SQL, Go, Java, XML, and C with C++. `NCodeReader` and `NCodeTokenizer` are what the
  languages with a grammar share; `NCodeScript` uses the reader too.
- `ui/web` `CodeEditor`, `DiffView` and `MergeView` take the seven names. They, and `CodeView`, color tags and
  attributes as the app does. The kit knows the files' endings.
- Seven match scenarios, and the scene `code-languages` with three files in the messy demo.

## Found by comparing unit by unit

The match check let these through for the languages that were there, as they are few pixels. All fixed:

- HTML, Svelte and CSS: tags and attributes had the colors of types and properties, not their own.
- Rust: dots were operators, escapes in a string and `#![...]` had a color, and `&&` after `if let`.
- CSS: the screen of an `@import`, sums in `:nth-child`, the value in `@supports`, a declaration without a colon and a
  string that never ends. Markdown: a backslash that breaks a line. Python: the colon before a format.
- TypeScript: the key of a mapped type, and a type after `{ name = "you" }`.
- Rust used up the stack for brackets deep in brackets; it stops at a hundred now, like the others.

## Differences from the current app

- Four lines of broken code: `sample.rs` 31, `sample.java` 90 and 94, `sample.cpp` 108. The web's parser repairs them in
  a way of its own. They are listed in `Samples.swift`, and a line that becomes right must leave the list.
- Tags in `.tsx` and `.jsx` (G38): their names are read as code. 4 of 10 lines differ in each sample.
- Odd, and copied because the current app does it: in Go a `nil` that ends its line has no color when another
  statement follows, in PHP `&` has none, and `$this` has the color of a property before an arrow.

## Decisions

- `CodeLanguageTests` moved to `NibtreeCodeTests`, where Linux runs them. The colored pieces of each sample are checked
  by `CodeSampleTests` there, not in `NibtreeUITests` as the part file says.
- `ui/web` was changed more than the part says: without the tags' colors both twins would have differed from the app.

## Left

- Part 20: the other seven languages; what it should know is in G15.
- Part 31: diffs with thousands of lines may have the fault that the editor had (G39).

## By hand

- Open a file of each language in both apps, in light and dark.
- Open a file of thousands of lines, scroll by the scroll bar, jump to its end and back, and type at its start.
- Type in the middle of a comment block, and press Cmd+/ in a PHP, SQL and YAML file.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51996202932 | `d7da60af` (part 18) | L, A | 3 tests failed in each; the pictures show no editor |
| 51999552751 | `dae33699` | L | the measurements above; 9 issues in 3 tests, which the way it ran with explains |
| 52009636803, attempt 1 | `45f60cb8` | A | 71 of 71 window tests; failed as the kit's tests stood still (part 61) |
| 52009636803, attempt 3 | `45f60cb8` | L | 798 of 798 tests; match failed for six new scenarios, by their size |

The run of the last push is on the pull request: it cannot be named in its own commit.
