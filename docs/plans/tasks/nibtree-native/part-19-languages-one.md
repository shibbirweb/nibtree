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

Read 2026-12-27 while part 18 was reviewed. Names are fixed; what is inside may change when the compiler says so.

- **First make the colors testable on Linux**, as macOS runners are scarce and this part and part 20 are colors only.
  `NCodeHighlight`, `NCodeSheet`, `NCodeInk`, `NCodeLanguage` and the `Logic/NCode*` highlighters use no AppKit and no
  SwiftUI. Put them into a target of their own in `ui/swift/Package.swift`, `NibtreeCode`, with a test target
  `NibtreeCodeTests`. On Linux the package offers only these two (`#if os(Linux)` around the lists in the manifest).
  - `NibtreeUI` depends on it. `NCodeLanguage` is public there: keep the name reachable for apps that import only
    `NibtreeUI` (`@_exported import` or a public typealias; say which and why). What `NibtreeUI` needs of the rest gets
    `package` access, not `public`.
  - What needs a font, a color or `CGFloat` stays in `NibtreeUI`.
  - A Linux job in `.github/workflows/native.yml` builds and tests it, next to "Native kit", when `ui/swift` changed.
- **Let the web say what is right.** A script `ui/swift/scripts/code-inks.ts` (Bun, no browser) takes the samples in
  `ui/swift/Tests/NibtreeCodeTests/Samples/<language>.*`, runs the very grammars and versions that
  `src/lib/editor/languages.ts` loads, with the current app's highlight style, and writes for each sample the runs of
  units with their ink to `<sample>.inks.json`. The Swift test compares unit by unit and prints the first differences
  with their line. The Linux job writes them again and fails when the committed ones are old, as the design tokens do.
  - Whole documents: ask the parser until the tree is complete (`ensureSyntaxTree`), not only what is in view.
  - Do the ten languages that are there too. What differs is a finding: fix it when it is small, else list it in the
    results with the sample. Do not change a sample to make it pass.
- Then the seven: `php`, `yaml`, `sql`, `go`, `java`, `xml`, `cpp` in `NCodeLanguage`, one file or more each, under 300
  lines, `NCodeRust` as the pattern. They are Lezer grammars on the web: read the grammar and its `styleTags` in
  `node_modules/@codemirror/lang-*` and `@lezer/*`. The colors come from the style tags, not from taste.
  - `php` starts as HTML and changes at `<?php`; reuse `NCodeMarkup`, which holds scripts and styles already. `sql` is
    the standard dialect that `sql()` without options takes. `cpp` is for C as well. `xml` marks a wrong closing tag.
  - A string or a comment that never ends colors to where the web does. Broken code must never crash, hang or color
    outside of the text: a test cuts every sample at every place and runs each piece, and one feeds random units.
- Speed: a file of 20,000 lines of each language is colored in a time that grows with its length, not with its square:
  the test compares 5,000 with 20,000 lines and prints both. `NCodeEditorStore` colors long texts away from the main
  thread already.
- `ui/web`: its `CodeEditor` takes the same names, for the scenarios `code-editor-<language>` and the match check. Ask
  for each grammar by a dynamic import, as the app does, so nothing loads for a file that is not open.
  `ui/web/docs/components/CodeEditor.md` and its Swift twin list the names, and `COMPONENTS.md` is written again.
- Kit, `Rules/FileLanguage.Grammar`: the seven, with their endings from `GRAMMARS`; App: `NCodeLanguage(of:)` in
  `FileView.swift`. `tsx` and `jsx` on the web are grammars of their own: compare one sample of each with what `ts` and
  `js` do here, and say what differs.
- Scenes: `code-languages`, a file of three of the new languages in groups beside each other, which part 18 made
  possible.
- Part 20 does the other seven in the same way and ends G15; write down there what it should know.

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
