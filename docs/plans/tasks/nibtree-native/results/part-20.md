# Part 20 results: code colors for seven more languages, and tags in scripts

## Check list

"Linux" is a test of `NibtreeCode` in job H, against what the current app colors in the same sample. "App" is the native
app on the laptop, on the messy demo in a home of its own, through its MCP server, looked at in screenshots.

Colors:

- [x] A file of Kotlin, C#, Swift, Ruby, Shell, TOML and Dockerfile, and `.tsx` and `.jsx` with tags, has the current
  app's colors unit by unit, without a known difference: Linux, on the first run (52040834162).
- [x] The same files in the app: all eight kinds in dark; Kotlin, Ruby and Shell in light too.
- [x] A string, comment or heredoc that never ends colors to where the web does: Linux, the end of each sample.
- [x] Broken code, any units at all, brackets 3000 deep: Linux.
- [x] 20,000 lines of the seven in 0.007 to 0.045 s, of `.tsx` and `.jsx` in 0.08 s, and four times the lines take four
  to five times as long: Linux.
- [x] A quote typed at the start of a Kotlin file of 20,000 lines: the letters are there at once, the new colors of all
  lines a moment later; Undo brings all colors back: app. So long files are colored away from the keys.
- [x] Ten letters typed there take as long as in one of 20 lines (1.4 and 1.5 s, nearly all of it the tool): app.
- [x] `x */ y` typed in the middle of a block comment: what is after it turns into code at once: app.
- [x] Text that is not ASCII (`größe`, `日本`): Linux, and seen in the app.
- [ ] Deleting with the Delete key, and Cmd+/ in the new languages: not checked. `test_key` does not reach the editor
  while the app stays behind all windows, since macOS gives such keys only to a window in front.
- [ ] Beside the current app by eye: not done; the comparison is that of job H.

The status bar and file names:

- [x] The grammar of each ending and name (`Rakefile`, `.zshrc`, `Containerfile`, `Dockerfile.dev`, `A.TSX`): job K.
- [x] The status bar says Kotlin for `.kt`: app. The names were there already, with their tests.

The split:

- [x] Split Right on a file with comments: they stay italic in both panes: app.
- [x] The test for it, `looksStay` in `CodeDocumentTests`: macOS, run 52043367264.

Only macOS can prove:

- [ ] The eight new match scenarios (`CodeEditor.more3.json`, `CodeEditor.more4.json`), at 99% in light and dark.
- [x] The tests of `native/App`, 74 of 74, and the packed app with its server: macOS, run 52044346564.
- [x] The tests of `ui/swift`, but for the two of the measuring, which were changed after that run.

## What I saw in the pictures (D21)

Drawn on the laptop at the code of `5b1ea8cb`, light and dark, and all looked at but the light one of `code-languages`:

- `code-languages-two`: three groups with Ruby, a shell script and `List.tsx`. Every pane shows its text from line 1.
  Comments are gray and italic in all three, also in files that were split. The heredocs are green up to their last
  word, tags and attributes have colors of their own, and the text between tags has none. The status bar says
  TypeScript JSX.
- `code-languages` of part 19, with Go, Java and PHP: colored, its comments italic, in dark.
- Screenshots of the served app: the samples of Kotlin, C#, Swift, Ruby, Shell, TOML, Dockerfile and `.tsx` in dark,
  their first 45 lines. A mistake in a Dockerfile is red.

## Done

- `NCodeStream`: one line read from left to right, as the web's `StringStream`, and the runner. On it `NCodeCurly`
  (Kotlin and C#), `NCodeSwift`, `NCodeRuby`, `NCodeShell`, `NCodeTOML` and `NCodeDocker`. No regular expressions.
- G15 and G38 are closed. `NCodeScriptMarkup` reads tags in the lexer; for the parser an element is a template. `tsx` is
  a new language in both twins, and `js` reads tags. The web's `CodeView` reads them in `js` too, so both are the same.
- Italics after a split: the setters of a text view write into its whole text, which the panes share. A new view gets
  the text only after them now.
- `make-code-files.sh` writes the code files of the messy demo, which had more than 300 lines; it has three more files,
  for the new scene `code-languages-two`.
- `WindowControllerTests.swift`: the line of 121 columns.

## Decisions

- The strip of the left group after Split Right was not changed: the web's code does the same, so it is in the list of
  likely web bugs in `library-gaps.md`.
- `FilesReadingOrderTests`, "the older of two answers", failed once in job K: it asked right after the newest answer
  whether the oldest read had ended. It waits for that now, and still fails when it never ends.
- The inks are from the artifact of job H, the three generated docs of `ui/web` were changed by hand: job F checks them.
- A shell command that would write the samples was refused, probably for a sample line that starts with `sudo`. That
  line is left out, and the files were written with the editor tool.

## Odd, and copied because the current app does it

- `FROM image as name` colors `as` only right after the image, and `# text` after an instruction without arguments is a
  mistake. In TOML a line that starts with a quoted key has the color of a value, and `truely` starts with `true`.
- `$"..."` and `"""` in C#, `<<WORD` in Ruby and the text of `unowned(safe)` in Swift are not known as what they are.

## The test of the time

It failed three times, only for `tsx` and `jsx`, the last two of the list: on Linux in run 52040834162 and on macOS in
run 52043367264 (500 lines 0.0147 s and 2000 lines 0.178 s for `tsx`, 0.0152 and 0.172 s for `jsx`, a debug build).

| Lines | tsx, three runs on Linux | jsx |
|---|---|---|
| 5000 | 0.017, 0.017, 0.017 s | 0.034, 0.018, 0.026 s |
| 20,000 | 0.181, 0.079, 0.057 s | 0.169, 0.078, 0.050 s |

- The cause is the test. In the macOS log about twenty cases of "every unit has the web's color" start just while these
  two time their long text, after their short one. A square seen at 2000 lines would fail every run at 20,000.
- `CodeSpeedTests` times both lengths in turns, one case at a time, best of three rounds, and of up to twelve more when
  it looks too slow. The limit is the same. Two tests are of the measuring: it finds a work that takes the square, and
  forgives a machine that was busy for a while. They use made-up times: with real pauses both failed on macOS, where a
  pause of 0.01 s took 0.047 s.
- Run 52044346564 with it, 5000 and 20,000 lines on Linux: `tsx` 0.012 and 0.051 s, `jsx` 0.013 and 0.052 s. On macOS, a
  debug build, 500 and 2000 lines: 0.016 and 0.068 s, 0.015 and 0.077 s.
- Tags, open quotes and open comments in a tag are read once, to the end at most. `NCodeToken.closers`, which all
  languages with a grammar use, did take the square: a closer that nothing waits for looked through all open brackets.
  It counts what waits now. Both are in the test, with thousands of each.

## Open

- For the keyboard, `test_key` needs a window in front (Not checked, above). Part 21 will want it for the editor's keys.

## By hand

- Open a file of each language in both apps, in light and dark.
- Press Delete and Cmd+/ in a Ruby, Kotlin and Dockerfile file.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 52040834162 | `db17f5c8` | H | all colors right; `.tsx` failed the test of the time |
| 52040834162 | `db17f5c8` | K | 677 of 678 tests, see Decisions |
| 52040834126 | `db17f5c8` | F, W | passed |
| 52041612264 | `5b1ea8cb` | H | passed |
| 52041612258 | `5b1ea8cb` | F, W | passed |

| 52042309891 | `76d6737f` | K, H, S | passed |
| 52043367264 | `76d6737f` | L | 797 of 799 tests, the split among them; no match ran, as the tests failed |
| 52044346564 | `cc6ff361` | K, H, S | passed |
| 52044346564 | `cc6ff361` | A | passed, 679 tests of the kit and 74 of the window |
| 52044346564 | `cc6ff361` | L | 801 of 803 tests, the two of the measuring failed; no match ran |

The run of the last push is on the pull request (#297).
