# Part 58 results: Test everything

Branch `feat/GM-215-swift-test-everything`, draft PR #271 into `feat/GM-146-swift-ui-library`.

## Stage 1: build, tests, stories

Passed, last on `d4b1a9ac`: CI run 51597544190, job 159495281886 (build with
warnings as errors, 710 tests, every story). Fixed:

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

Third full run (CI run 51564100172, job 159366439583): 730 of 732 pass. Fixed since: `markdown-preview-long-words` (a
line may break between a space and a slash).

Fourth full run (CI run 51573803365, job 159432685131): **731 of 732 pass**.

Open: `reorder-list-groups`, 99.97% near but 98.80% at the same spot (99% needed). The text under the message box is
one device pixel too low. The box is 66.17 points high, and the numbers fit SwiftUI rounding the stack around it up to
66.5 (a guess from the pixels, not measured). `NExactHeight` helps only where `NStackLayout` places the text area
itself; `NReorderListRows` gets the rounded height of the stack. Two things tried did not work: rounding the rows
(WebKit keeps the fraction, `text-area-mono-rows` shows it), and an alignment guide with the exact bottom (no pixel
changed, and it does not build with warnings as errors). Next to try: the exact height of the `NStack` itself, out of
`NStackLayout`.

## Stage 3: speed

Not fixed yet. First full timing (jobs 159398701654, 159398701670 of run 51573803365, 159366439047 of run
51564100172): 635 of 732 scenarios are faster than the web. The 97 others, as Swift / web ms, the worst component first.
`fieldset-dim`, `toolbar-top-bars` and `toolbar-boxed-bars` are rows of `ci-baseline.md`; `zoom-bar-fitted` is not.

Most are empty or very small scenarios: what costs is a component's fixed part (states, focus, hover and key watches,
`ViewThatFits`, overlays), not its drawing. Start there: `docs/wiki/developer/Swift-UI-Speed.md`.

- CommandPalette: `command-palette-empty` 169.1 / 47, `command-palette-wide` 328.9 / 283,
  `command-palette-wrapped-hints` 225.8 / 159, `command-palette-plain` 200.6 / 54, `command-palette-first-pickable`
  245.1 / 125, `command-palette-recent` 412.4 / 387.
- RichEditorHost: `rich-editor-host-loading` 55.8 / 25, `rich-editor-host-failed` 58 / 26, `rich-editor-host-empty` 57
  / 17.
- MarkdownPreview: `markdown-preview-plain-code` 135.9 / 92, `markdown-preview-long-words` 155.9 / 92,
  `markdown-preview-empty` 108.5 / 37, `markdown-preview-hidden` 98.8 / 35.
- Tree: `tree-named-icons` 145.1 / 112, `tree-long` 217.6 / 199, `tree-files` 242.1 / 237, `tree-empty` 66.8 / 27,
  `tree-no-rows` 82.5 / 31, `tree-single` 182.2 / 148, `tree-drop-root` 190.5 / 161, `tree-custom-icons` 389 / 298,
  `tree-content` 137.7 / 117, `tree-empty-long` 77.3 / 32.
- MediaView: `media-view-pdf-message` 66.8 / 30, `media-view-binary-message` 32.5 / 21, `media-view-image-actual`
  118.9 / 117, `media-view-image-unreadable` 148.7 / 119, `media-view-binary` 62.5 / 46, `media-view-image-loading`
  141.2 / 75, `media-view-binary-long-name` 40.7 / 31.
- SplitGrid: `split-grid-one` 56.4 / 30, `split-grid-handles` 187.2 / 147, `split-grid-two` 152.8 / 134,
  `split-grid-long-text` 144.7 / 120, `split-grid-nested` 171.9 / 138, `split-grid-empty-group` 101.4 / 59,
  `split-grid-rounded` 235.5 / 202.
- List: `list-field-enters` 146.3 / 110, `list-empty` 51.4 / 28, `list-multiple` 211.3 / 203.
- ReorderList: `reorder-list-empty` 48.3 / 27, `reorder-list-one` 53.2 / 39.
- Dialog: `dialog-split-head` 158.9 / 119, `dialog-message-long` 156.5 / 115, `dialog-form` 163 / 114,
  `dialog-panel-empty` 96 / 58, `dialog-message-bare` 103.6 / 59, `dialog-split` 126.1 / 95, `dialog-message` 153 /
  108, `dialog-icon` 165.9 / 134, `dialog-panel-icon` 145.7 / 143.
- PickList: `pick-list-branches` 132.8 / 84, `pick-list-pinned-only` 61.1 / 45, `pick-list-filtered` 121.8 / 95,
  `pick-list-nothing` 62.8 / 51, `pick-list-long` 112.5 / 96, `pick-list-empty` 53.5 / 41.
- DataTable: `data-table-cells` 241.7 / 205, `data-table-long-names` 162 / 143, `data-table-plain` 145.4 / 134,
  `data-table-large` 142.3 / 96, `data-table-empty-plain` 49.3 / 34, `data-table-fills` 208.9 / 171,
  `data-table-small` 206.5 / 147, `data-table-relaxed` 177.1 / 120, `data-table-medium` 143.2 / 93.
- AppShell: `app-shell-empty-slots` 72.9 / 50, `app-shell-editor-only` 55.2 / 41, `app-shell-fills` 135.7 / 118.
- TerminalScreen: `terminal-screen-starting` 38 / 30, `terminal-screen-failed` 42.9 / 40, `terminal-screen-ready` 31.9
  / 22, `terminal-screen-starting-empty` 45 / 35, `terminal-screen-failed-message` 36.7 / 33, `terminal-screen-hidden`
  73.1 / 52, `terminal-screen-starting-long` 41 / 35, `terminal-screen-failed-empty` 48.5 / 37, `terminal-screen-drop`
  64.4 / 51.
- Toolbar: `toolbar-boxed-bars` 584.2 / 439, `toolbar-top-bars` 495.4 / 446.
- ElementHost: `element-host-empty` 26.5 / 20.
- CommitGraph: `commit-graph-in-table` 155.1 / 118.
- AppHeader: `app-header-empty` 155.9 / 122.
- TabStrip: `tab-strip-empty` 121.6 / 96.
- Popover: `popover-menu` 79 / 76, `popover-empty` 70.8 / 56.
- CodeBlock: `code-block-wraps` 60.6 / 48, `code-block-output` 42.6 / 36, `code-block-boxes` 103.7 / 98,
  `code-block-empty` 61.8 / 52.
- WindowLayer: `window-layer-bar-only` 51.4 / 44, `window-layer-empty` 26.6 / 22.
- Fieldset: `fieldset-dim` 38.6 / 33.
- ZoomBar: `zoom-bar-fitted` 81.6 / 71.
- SplitButton: `split-button-action-disabled` 126 / 113.
- MenuBar: `menu-bar-empty` 51 / 47.
- Table: `table-empty` 23.8 / 22.

### What a view costs (measured in CI, run 51608106920)

`NibtreeShowcase --probe` (`SpeedProbe.swift`, temporary) times 200 copies of a 300 x 40 box, 6.7 ms, with one thing
added:

- `.focused($state)` after `.focusable()`: **+9.3 ms**, the dearest by far. `.focusable()` alone costs 0.9.
- `ViewThatFits` +46, `ScrollView` +25, an `if` with a `@State` in an overlay +3.4, `GeometryReader` +2.8.
- Each other modifier +0.5 to +2: hover, tap, key press, `onChange`, `onAppear`, accessibility, clip, opacity.
- A second canvas in the same layout +1.0, a layout in a layout with its canvas +4.1.
- `NStack` +7.1 around one view, `NText` +9.8, `NButton` +15.5, `NEmptyState` +14 to +17, `NInput` +18.

So the slow scenarios are slow by their number of layouts, modifiers and choices, not by drawing. The fix is one layout
and one canvas per component, with the caller's views placed straight in it (`subviews[range]` in `NStackLayout`).

Fixed so far, all built and tested (run 51610676470, job 159521952641: 710 tests, every story):

- CommandPalette, Dialog, RichEditorHost, Tree: one layout each; the highlight and a page that fits need no second pass
  and no AppKit view.

- Second batch (run 51612035722: build, 710 tests and every story pass in job 159526432111): Stack, Button, SplitGrid,
  WindowLayer, MenuBar, CodeBlock, MediaView, TerminalScreen, ReorderList (empty), AppShell, EmptyState, PickList and
  DataTable (rows of only words are one canvas), AppHeader. Timed in jobs 159526432308 and 159526432240: 36 of 72
  pass; 64 of them failed before, and 28 of those pass now. Swift / web before and after: `command-palette-plain` 3.71
  to 1.15, `rich-editor-host-empty` 3.35 to 1.02, `data-table-medium` 1.54 to 0.72, `pick-list-branches` 1.58 to 0.48.
- Third batch (run 51624004674): Popover, TreeRow, ZoomBar, SplitButton, Fieldset, MarkdownPreview, MarkdownView, List,
  ElementHost, and one `@State` per component (each costs about 1.1 ms).

Some nearly empty scenarios may never pass: `tree-empty-long` is 63 / 29, and the focus, keys, hover, drag and
VoiceOver a tree has cost more than 29 ms by themselves. Leaving them out would only be for the timing.

`reorder-list-groups`: found in the pictures. Every box and line is at the same pixel on both sides; only the words
under the message box are one pixel low. `NTextCanvas` rounded the baseline before it added the 0.17 points SwiftUI
rounds away, and Core Graphics then put the glyphs on the next pixel. It now passes that shift as the `phase`.

`.focused` costs 7.5 to 8 ms in every form (run 51624004674), only reading the focus 1.6.

Temporary, to take out before the last run: `ui/swift/parity/speed-ids.txt` and its lines in `scripts/parity.ts`,
`SpeedProbe.swift`, `SpeedProbeParts.swift`, the call in `ShowcaseApp.swift`, two steps in `ci.yml`.

## Web bugs, left as they are

- MarkdownEditor (or WebKit): once the editor lost the focus, its first block was not drawn in the pictures. Seen only
  there; worth a look in the app: open a file in the rich editor, then click outside it.
- `PatchView.svelte`: an empty line after every patch, before the note.

## Handoff

- Done: stage 1, and stage 2 but for one scenario. Both frontend jobs pass on `d4b1a9ac`.
- Left: `reorder-list-groups` (Stage 2, Open), then stage 3: 97 speed scenarios, 3 of them baseline rows.
- Not seen by any check: everything the "By hand" lines of parts 8 to 57 name. No app ran.
- Decisions for the advisor: the speed check is three CI jobs (`ci.yml`), so there are five Swift jobs, not three.
  `toast-host-one` and `toast-host-long` are 20 points wider and `list-long-names` got its missing names; no limit
  changed.
- For the chapters (D10): `Swift-UI-WebKit.md` lacks the rules found here: the ellipsis of a cut span, long words,
  breaks around a slash, wrapped text in a column, bullets, the caret's room, `content-visibility`.
- CI: macOS jobs that wait about 15 minutes are cancelled. `gh run rerun --job <id>` starts one again, once its run has
  ended. A push cancels the run before it, so push rarely.
