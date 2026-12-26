# Part 19: Code colors: PHP, YAML, SQL, Go, Java, XML, C and C++

## Goal

Seven more grammars in the library's highlighter, with the current app's colors.

Features begun or continued, not finished: `code-appearance` (until part 23).

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-18.md`.
- `library-gaps.md`: G15.
- What it must do, in `docs/wiki/`: `usage/Code-Appearance.md`, `developer/How-Code-Appearance-Works.md`.
- `ui/swift/Sources/NibtreeUI/Components/NCodeEditor.swift` (`NCodeLanguage`), and `Logic/NCodeRust.swift` as the
  pattern.
- `src/lib/editor/languages.ts` and the grammars it loads.
- `ui/swift/parity/CodeEditor.languages.json`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NCodeLanguage` has `plain, ts, js, svelte, html, css, json, md, python, rust`. On the web these seven come from
  CodeMirror's own parsers (`src/lib/editor/languages.ts`).
- The colors of Rust and Python were written from the grammars; what the match check found on them is in
  `swift-ui-library/results/part-58.md`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Add the names to `NCodeLanguage` and one highlighter each: php, yaml, sql, go, java, xml, cpp. Pure Swift, one file
   or more each, under 300 lines.
3. Add a scenario for each language with a page of real code: comments, strings with escapes, nested blocks, numbers,
   a mistake in the code.
4. Give the web side of the scenarios the same languages (`ui/web` `CodeEditor` takes the same names).
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `CodeLanguageTests` in `NibtreeUITests`: for each language, the colored pieces of its sample.
- Tests: The new `CodeEditor` scenarios match to 99% in light and dark (job L).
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
