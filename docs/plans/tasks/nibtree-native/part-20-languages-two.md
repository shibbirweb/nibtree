# Part 20: Code colors: Kotlin, C#, Swift, Ruby, Shell, TOML, Dockerfile

## Goal

The last seven grammars, and the map from file names to languages.

Features begun or continued, not finished: `code-appearance` (until part 23).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-19.md`.
- `library-gaps.md`: G15.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`.
- `ui/swift/Sources/NibtreeUI/Components/NCodeEditor.swift` (`NCodeLanguage`), and `Logic/NCodeRust.swift` as the
  pattern.
- `src/lib/editor/languages.ts` and the grammars it loads.
- `ui/swift/parity/CodeEditor.languages.json`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- On the web these seven are CodeMirror legacy modes: small line by line readers, so they port almost as they are.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-27, after part 19 was merged. Three facts of this file are old: the library's languages are the target
`NibtreeCode` now (Linux builds and tests it), the names for the status bar are in `FileLanguage` already with
their tests, and `CodeLanguageTests` is in `NibtreeCodeTests`.

**First, two faults that were seen in the running app** (advisor, 2026-12-27, with part 62's tools):

- Split a tab, and all comments of that file lose their italics, in both panes and for good. The init of
  `NCodeEditorText` (line 95) sets `font`, and `NSTextView.font` writes into the whole text, which the panes share.
  `inks` still says italic, so nothing puts it back. Headings and bold words of Markdown must suffer too. A pane of a
  text that is there must change nothing in it. It also lays the text out again, which costs time in a long file. Test:
  the attributes of the storage are the same before and after a second pane, with a comment in it.
- After Split Right the strip of the left group does not scroll to its own tab when that is out of sight (part 62 found
  it, part 18 made it). If it is not small, list it in `library-gaps.md` instead.

**Where a language is added** (part 19 did seven the same way, look at its merge 9123724f):

- `NCodeLanguage` and `NCodeHighlight`; `FileLanguage.Grammar` with its endings, and the switch in `FileView.swift`.
- `NCodeEdits.commented()`: `//` for Kotlin, C# and Swift, `#` for Ruby, Shell, TOML and Dockerfile.
- `ui/web`: `CodeLanguage` and `languageSupport` in `editor/languages.ts` (with `StreamLanguage`, as `legacy()` in
  `src/lib/editor/languages.ts`), `docs/surfaces.ts`, then the generated docs.
- `Samples/sample.<ending>`, its row in `Samples.swift`, its inks from the artifact `code-inks` of job H.
- A match scenario in a new file `ui/swift/parity/CodeEditor.more3.json`: no line over 62 letters (a tab counts four),
  or the web shows a scroll bar and the sizes differ (G40).
- A sample's name decides its grammar: `sample.kt`, `.cs`, `.swift`, `.rb`, `.sh`, `.toml`, `.dockerfile`.

**How the web reads these seven** (`@codemirror/legacy-modes/mode/*.js`, run by `StreamLanguage` in
`@codemirror/language`). Port the runner once, `NCodeStream`, and each mode on top of it, function by function:

- One line at a time, without its line end. The state goes from line to line. An empty line calls `blankLine`.
- `token` is called until the line ends. When it did not move, it is called again, ten times at most; then the web
  throws. Here it steps over one unit instead. Dockerfile's "fail safe" rules and Swift's strings count on that.
- After a token that starts past unit 10,000 of a line the rest of that line has no color.
- `StringStream` works in UTF-16 units, as `NCodeSheet` does. `\s` in JavaScript holds more spaces than ASCII's, the
  no-break space for one; `\w` and `\b` are ASCII only.
- The names a mode returns are not the inks: `defaultTable` in `@codemirror/language` turns `def`, `type`, `builtin`,
  `variable-2`, `string-2`, `attribute`, `property`, `error` and others into tags, and `code-inks.ts` has the letters.
  Write one table from name to ink, and let the samples prove it.
- No `Regex` and no `NSRegularExpression`: they are slow and differ in small things. Every pattern here is short enough
  to be read by hand. `NCodeReader` and `NCodeTokenizer` are for languages with a real grammar: do not use them.

**What to look out for in each**:

- `clike.js` (Kotlin, C#) keeps a stack of contexts, and it decides a color: `def` only at the top scope. Port
  `pushContext`, `popContext`, `isTopScope`, `prevToken` and `typeAtEndOfLine`, not only the word lists. `typeBefore`
  looks at the line before the word with a pattern: read back from the word, or a long line takes the square of its
  length. `isTopScope` walks the stack for each word: keep the answer in the context.
- C#: `@"..."` with `""` in it over many lines, `@name` is `meta`. `$"..."` has no rule of its own, so it is colored
  as the web does it, not as it should be. The same is true of `"""` in C#.
- Kotlin: comments in comments, `"""`, and `${` in a string, which skips to the next `}` on that line.
- Swift: a stack of tokenizers. `\(` in a string reads code until its bracket, strings in it too. `"""` and comments in
  comments. The keys `unowned(safe)` can never match, as on the web.
- Ruby: heredocs, `%w[...]`, `#{}`, and whether `/` starts a pattern or divides. Read `regexpAhead`
  and `lastTok`.
- Shell: a stack too, `$(`, `${`, backquotes and heredocs. The end of a heredoc is a line equal to its word.
- TOML: the key side and the value side of a line, `[[tables]]`, dates, arrays over many lines.
- Dockerfile: `simple-mode.js` with its states, `pending` tokens and `push`/`pop`. Its patterns ignore case.

**Samples**: 40 to 110 lines of real code each, with every rule of its mode in it at least once, text that is not ASCII,
and at the end what never ends (a string, a comment, a heredoc). The tests of part 19 then come by themselves: every
unit's color, a cut at every place, any units at all, 3000 brackets deep, and a time that grows with the length. Aim at
no known differences: these modes do not repair code, so there is no reason for one. Add the new words to `noise`.

**After the seven: G38**, tags in `.tsx` and `.jsx`. The current app reads `.js`, `.mjs`, `.cjs` and `.jsx` with tags,
`.tsx` as TypeScript with tags, and `.ts` without. So `js` learns tags, and `tsx` is a new language in both twins.
`Sample.withTags` prints what differs now; move both into `Sample.all`. If that grows past a third of this part, stop,
leave G38 open and say how far you came.

**Try it for real** with `local-native` (read its head: `build`, `serve`, `cli`, `stop`, `clean`). Write a file of each
language into the served demo with `write_file`, open it with `open_file` of part 62, and look at a screenshot in light
and dark. Then type with `test_type`: a quote at the start of a long file, which colors all of it anew, and its
deletion; a letter in the middle of a block comment. Part 19 left both open. A file of 20,000 lines must stay quick to
type in. `trash_paths` is off there and stays off, and nobody uses Move to Trash in it: macOS takes the owner's real
Trash, also with a home of its own.

**Pushing**: push first, wait until the run is listed, and mark the pull request ready after that. Both in the same
second make one run cancel the other, the one with the macOS jobs.

**A small one on the way**: `native/App/Tests/NibtreeScreensTests/WindowControllerTests.swift:29` is 121 columns.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Add the names to `NCodeLanguage` and one highlighter each: kotlin, csharp, swift, ruby, shell, toml, dockerfile.
   Pure Swift, one file or more each, under 300 lines.
3. Add a scenario for each language with a page of real code: comments, strings with escapes, nested blocks, numbers,
   a mistake in the code.
4. Port the map from file names to languages into the kit, with the names the status bar shows.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `CodeLanguageTests` in `NibtreeUITests`: for each language, the colored pieces of its sample.
- Tests: The new `CodeEditor` scenarios match to 99% in light and dark (job L).
- Tests: `LanguageNameTests`: the cases of `languageName.test.ts` (file names, extensions, `Dockerfile.dev`).
- Edge cases tried on the messy demo, each marked checked or not in the results file: A string or comment that never
  ends; A file of 20,000 lines: colored off the main thread; Typing in the middle of a comment block.
- Every job named under Known facts passes on the PR's last commit.
- G15: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): Open a file of each language in both apps.
- Do not tick README Status: the advisor does after the merge.
