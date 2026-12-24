# Part 58 results: Test everything

Branch `feat/GM-215-swift-test-everything`, draft PR #271 into `feat/GM-146-swift-ui-library`.

## Stage 1: build, tests, stories

Passed: CI run 51554144719, job 159333113314 (build with warnings as errors, 710 tests, every story). Fixed:

- `NNotice`: its `body` sits in an extension, where Swift does not make it a view builder, so it needs `return`.
- `NListCore.onNearEnd`: a plain closure, as the list's own is; the main actor type refused it.
- `NMergeView`: the result's edit closure has a type of its own; inside the call the compiler gave up.
- CrumbPopup story: its coordinate space's name is `nonisolated`, as `onGeometryChange` reads it off the main actor.
- `NElementView`: private members are final, or the debug build does not link its subclass in another file.
- `NCodeEditorText`: a long text has its full height before it is scrolled. The layout manager estimated it, so a merge
  pane that follows another one stopped too early (`MergeViewPaneTests.scrolling`).
- Three expectations compared an `Int` or a `Double` with a `CGFloat` inside `#expect`, which is never equal. Same
  values, now of one type.
- The prop check (`scripts/parity/props.ts`) stopped reading a component's harness at an argument such as
  `default: true`, so it reported props that are read. It now ends only at a `case` or `default:` that starts a line.
- PeekPanel: `peek-panel-bare` names its height, `large` (the default), which no scenario did.

## Stage 2: match

First full run (CI run 51531826017, job 159259738248, commit `672eebfd`): 681 of 731 scenarios pass. Fixed since:

- The web picture was cut at the page's 1000 x 800 window (`base.css` hides the rest), so larger frames failed:
  `app-shell-tints`, `code-editor-long`, `merge-view-kinds`, `merge-view-wide`, `rich-editor-host-wide`.
  `framePicture` (`scripts/parity/browser.ts`) makes the window as large as the frame.
- `image-canvas-fitted`, `image-canvas-zoomed-out`: WebKit kept the scroll bars of the moment before the image had its
  size. `NativePage.svelte` lays that box out anew before the picture; the timing does not run it.
- MarkdownEditor, MarkdownPreview: `ImageRenderer` drew their AppKit view as a yellow placeholder. `NLiveOnly` leaves
  it out under `nibtreeStill`.
- PatchView: the web has an empty line between the lines and the note (a line break in the template, under
  `white-space: pre`). Copied; see Web bugs.
- FileRow: a cut folder's ellipsis has the row's font and color. `list-long-names` never gave its rows their names.
- Button: a ghost button with only an icon keeps the gap to its empty label (6 points), as in AppHeader.
- EditorTab: a rounded single tab has the rounded left padding; a hint stands at the end of a cut name's box.
- Text: a word longer than its line stays whole (`keepsWords`). Stack: a child that wraps in a column takes all of its
  room, which `media-view-binary-long-name` shows when centered.
- TextArea: SwiftUI rounded its height up, which moved everything under it. It gives its exact one (`NExactHeight`).
  New scenario `text-area-mono-rows`.
- BulletList, MarkdownView: the disc has WebKit's fractions, and a line's height the font's exact numbers.
- CrumbPopup: a filter text longer than its field shows its end.
- ToastHost: `toast-host-one` and `toast-host-long` are 500 wide, not 480. The web's `max-width` counts the browser's
  window (1000) and the Swift side its own (the frame), and a balloon with its margins needs 484.

Second full run (CI run 51554144719, job 159333113334): 726 of 732 pass. Fixed since:

- MarkdownView, MarkdownPreview, MarkdownEditor: no line breaks after a slash, and baselines keep their fractions.
- The web picture of a MarkdownEditor left out the first block (`content-visibility: auto`), so
  `markdown-editor-lists` and `markdown-editor-quote` passed without their words and `markdown-editor-table` failed.
  `framePicture` draws every block.

The speed check takes two hours on one runner, so CI runs it as three jobs with a third of the scenarios each
(`--part`), and each result is printed as it is measured.

## Web bugs, left as they are

- MarkdownEditor (or WebKit): once the editor lost the focus, its first block was not drawn in the pictures. Seen only
  there; worth a look in the app: open a file in the rich editor, then click outside it.
- `PatchView.svelte`: an empty line after every patch, before the note.
