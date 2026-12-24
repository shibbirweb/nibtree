# Part 50 results: CodeEditor

- Done: `NCodeEditor`, the Swift twin of the web `CodeEditor`, written but **not compiled**: no Swift job runs before
  part 58 (D13). Same props, names and defaults as the web. Also its story, 14 parity scenarios in two files,
  `CodeEditorTests` and `CodeLanguageTests` (18 tests), the harness case and a web adapter that takes `value` as a
  list of lines and waits for the language.
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - One canvas draws the editor at rest (`NCodeEditorLook`). It becomes an `NSTextView` on TextKit 1 once the pointer is
    over it, it gets the keyboard, its code does not fit or it has `extensions`, and stays one. AppKit gives it undo,
    input methods, drag and drop and VoiceOver. A canvas of our own, as in `NMarkdownEditor`, would need all of them.
  - `ImageRenderer` cannot draw an AppKit view, so every scenario has code that fits.
  - `NCodeEditorSetter` gives each row the web's height and baseline, and breaks lines where `NCodeWrap` does.
  - The app's `extensions` are `NCodeEditorExtension`: `onready` gets the `NSTextView` and may return a cleanup.
  - `NCodeLanguage` is the web's `CodeLanguage`, for `NDiffView` and `NMergeView` too. JSON, Python and Rust got
    highlighters of their own; CSS uses the one pages had. `NCodeHighlight.inks(_:of:)` takes any of the ten.
  - Only what changes color gets new attributes. Code over 20,000 characters is colored off the main thread.
- Files (under `ui/swift`):
  - New in `Sources/NibtreeUI`: `Components/NCodeEditor.swift`; `Layout/NCodeEditorLook.swift`,
    `NCodeEditorLayout.swift`, `NCodeEditorView.swift`, `NCodeEditorText.swift`, `NCodeEditorPlaces.swift`,
    `NCodeEditorKeys.swift` and `NCodeEditorSetter.swift`; `Logic/NCodeEdits.swift`, `NCodeWrap.swift`,
    `NSelectionShape.swift`, `NCodeData.swift` (JSON), `NCodePython.swift` and `NCodeRust*.swift` (4 files).
  - Changed there: `Layout/NCodePage.swift`, `Layout/NCodeViewLook.swift`, `Logic/NCodeSheet.swift` and
    `Logic/NCodeLines.swift`.
  - `Sources/NibtreeShowcase`: `StoriesCodeEditor.swift`, `Parity/Groups/EditorCodeEditor.swift` and
    `EditorNodeLines.swift` (helpers out of `EditorNode.swift`) (new); `StoriesNavigation.swift` and
    `Parity/Groups/EditorNode.swift` (changed).
  - `parity/CodeEditor.json`, `parity/CodeEditor.languages.json`, the two test files, and
    `ui/web/src/native/adapters/CodeEditor.svelte` (new).
- Differences from the web that no scenario shows:
  - The selection is drawn over the active line. On the web that line's color hides it.
  - Return goes a step deeper after an open bracket, or a `:` in Python; CodeMirror reads the syntax tree.
  - `onchange` does not hear a `value` set from outside; on the web it does.
  - A read-only editor shows no caret. Spaces at the end of a wrapped row hang there in the live editor.
  - No key for block comments, the matching bracket or selecting by syntax.
- Open questions: `NMarkdownEditor` (part 48) mounts its AppKit surface at rest too, which `ImageRenderer` may draw as
  a yellow placeholder over the whole picture (`Swift-UI-Controls.md`). Not checked or changed here.
- For part 58, look first at:
  - Compile errors in `NCodeEditorText`, `NCodeEditorView` and `NCodeEditorSetter` (actor isolation of the layout
    manager's delegate), then the highlighters.
  - `CodeView` scenarios must not move: they share the changed `NCodePage`.
  - `code-editor-rust` and `code-editor-python`: a wrong color shows as a whole word that differs. The colors were
    written from the grammars and never compared.
  - `code-editor-wrap`: the line breaks. `code-editor-ts`: the first line's background, its number's color too.
  - Speed of `code-editor-heights` and `code-editor-empty`; the focus and hover watches are the first cost to cut.
  - By hand in the story: the words must not move when the pointer enters; type, undo, select over lines, Tab, move
    lines, an accent by holding a key, and scroll a 4000-line file with its numbers beside it.
- CI: see the pull request; only the two frontend jobs run.
- PR: PRNUM (draft, into `feat/GM-146-swift-ui-library`).
