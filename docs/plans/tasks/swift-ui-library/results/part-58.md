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

Fifth full run (CI run 51625880772, job 159573110664, commit `af6b5614`): **732 of 732 pass**, so stage 2 is done, with
the components rewritten for speed. The last one was `reorder-list-groups`: every box and line was at the right pixel,
but the words under the message box were one pixel low. `NTextCanvas` rounded the baseline before it added the 0.17
points SwiftUI rounds away; it now passes that shift to the drawing as its `phase`.

## Stage 3: speed (paused, D17)

The owner paused the speed check on 2026-12-25. CI times nothing now; `parity.ts --speed` still works, and the comment
in `ci.yml` says how to bring the three jobs back. `speed-ids.txt` and its code are gone.

First full timing (jobs 159398701654, 159398701670 of run 51573803365, 159366439047 of run 51564100172): 635 of 732
scenarios are faster than the web, 97 are not. Last timing of the short list (run 51633086542, job 159609553559, commit
`f822f420`): 46 of the 97 are faster now, 51 are not. By the one re-run (D8, job 159622996176) **51 are faster and 46
lose twice**: `tree-named-icons`, `media-view-image-unreadable`, `split-grid-long-text`, `toolbar-boxed-bars` and
`table-empty` won the second time. A scenario
dropped from the list as clearly faster counts by its own last timing. The 635 were not timed again after the rewrites.

Left, as Swift / web ms, the worst component first. `toolbar-boxed-bars` is a row of `ci-baseline.md`:

- Tree: `tree-empty` 58 / 26, `tree-no-rows` 46 / 21, `tree-empty-long` 59 / 27, `tree-drop-root` 173 / 147,
  `tree-single` 186 / 160, `tree-named-icons` 142 / 128, `tree-content` 118 / 107.
- MediaView: `media-view-pdf-message` 70 / 32, `media-view-image-loading` 118 / 72, `media-view-binary` 52 / 43,
  `media-view-image-unreadable` 133 / 118, `media-view-binary-long-name` 29 / 26.
- List: `list-empty` 58 / 35, `list-field-enters` 167 / 145.
- SplitGrid: `split-grid-one` 53 / 32, `split-grid-empty-group` 89 / 57, `split-grid-long-text` 108 / 93,
  `split-grid-handles` 188 / 164, `split-grid-nested` 160 / 142, `split-grid-two` 126 / 114, `split-grid-rounded` 227
  / 216.
- ReorderList: `reorder-list-one` 60 / 40.
- Popover: `popover-empty` 57 / 38.
- CommitGraph: `commit-graph-in-table` 147 / 99.
- AppShell: `app-shell-editor-only` 54 / 39, `app-shell-fills` 138 / 112.
- RichEditorHost: `rich-editor-host-loading` 25 / 18, `rich-editor-host-failed` 26 / 22.
- TerminalScreen: `terminal-screen-starting-empty` 44 / 32, `terminal-screen-starting-long` 44 / 32,
  `terminal-screen-starting` 41 / 33, `terminal-screen-drop` 55 / 46, `terminal-screen-failed-empty` 44 / 39,
  `terminal-screen-failed-message` 32 / 31.
- DataTable: `data-table-empty-plain` 56 / 41.
- Dialog: `dialog-panel-empty` 81 / 61, `dialog-message-bare` 64 / 52, `dialog-form` 154 / 138, `dialog-icon` 135 /
  123, `dialog-message` 111 / 101, `dialog-split-head` 165 / 151.
- AppHeader: `app-header-empty` 124 / 99.
- TabStrip: `tab-strip-empty` 128 / 103.
- WindowLayer: `window-layer-empty` 27 / 22, `window-layer-bar-only` 54 / 51.
- PickList: `pick-list-nothing` 50 / 42.
- Toolbar: `toolbar-boxed-bars` 601 / 505.
- CodeBlock: `code-block-wraps` 67 / 58.
- Table: `table-empty` 29 / 26.
- CommandPalette: `command-palette-plain` 53 / 49.
- MenuBar: `menu-bar-empty` 60 / 57.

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
- Third batch (runs 51624004674, 51625880772 and 51633086542): Popover, TreeRow, ZoomBar, SplitButton, Fieldset,
  MarkdownPreview, MarkdownView, List, ElementHost, TabStrip, and one `@State` per component.

`.focused` costs 7.5 to 8 ms in every form (run 51624004674), only reading the focus 1.6.

Written after the last timing and **never timed** (2026-12-25), each a commit of its own:

- Row, FileRow, SidebarRow and TreeRow (`NRowTaps`): one choice for a row's clicks in place of one in the other.
- TreeRow: no `if` for an icon view or a detail the tree does not have, and one state.
- SplitGrid: only a grid with `onFocus` has a watch and a focus; no choice in each group.
- TerminalScreen: only a failed screen with a detail hears the pointer.
- MediaView: a card's icon, name and details are one canvas (`NMediaCard.swift`), and one state.
- Dialog: one choice for the views of a question or a small form. AppShell: only the bottom panel can be hidden.

### Left on speed, once it goes on

- The 46 scenarios above, minus what the cuts just listed win. Many draw nothing or little (`-empty`, `-one`); whether
  those count is still the owner's question (see Handoff).
- A full timing of all 732. The 635 that were faster at first were not timed again after the rewrites. Run 51643705634
  began it, but no speed job ended: GitHub cancelled speed 2 (no runner), and the last push cancelled 1 and 3. So
  whether a rewrite made one of the 635 slower is not known.
- `.focused` costs 7.5 to 8 ms per 200 copies in Tree, List, ReorderList, Dialog and WindowLayer (option 2 in Handoff).
- The baseline rows: `fieldset-dim`, `toolbar-top-bars`, `toolbar-boxed-bars`, `zoom-bar-actual`.

## Web bugs, left as they are

- MarkdownEditor (or WebKit): once the editor lost the focus, its first block was not drawn in the pictures. Seen only
  there; worth a look in the app: open a file in the rich editor, then click outside it.
- `PatchView.svelte`: an empty line after every patch, before the note.

## Handoff

- Done: build, 714 tests, every story (274 pictures), match **732 of 732** and both frontend jobs, all in run
  51652721134 on `9338bbd2`, the untimed speed cuts included. Jobs: build 159662636816, match 159662637241,
  159662637212 and 159662637110 (244 each), frontend 159662637169 and 159662637322. No cut had to be reverted.
- Left: only speed, which is paused (D17): see "Left on speed".
- Open question for the owner, for when speed goes on: the scenarios left are nearly empty, or lose by 3 to 25%. A
  tree with nothing in it must still hear focus, keys, hover, drags and VoiceOver, which costs about 50 ms where the
  web's whole box takes 26. `.focused` is 7.5 to 8 of that in every form. Three ways on:
  1. Accept them: count a scenario only when it draws something, or by milliseconds per copy (most lose by
     less than 0.2 ms).
  2. Take the focus with a small AppKit view made on the first click. It saves up to 6 ms in Tree, List, ReorderList,
     Dialog and WindowLayer, but changes how the keyboard reaches them, so it needs a try by hand.
  3. Go on cutting: a few more rounds may win the ones that lose by less than 10%, not the empty ones.
- Changes in how things work, for a try by hand: the clicks behind a dialog and a palette, a palette's first frame and
  highlight, a tree's drag and right click, a split grid's `onFocus`, a failed terminal's selectable detail, a pick
  list and a data table by pointer, the focus of a read-only page.
- VoiceOver: a dialog's plain title and a palette's status are read from the canvas; a pick list's rows as before.
- Not seen by any check: everything the "By hand" lines of parts 8 to 57 name. No app ran.
- Decisions for the advisor: match is three CI jobs, speed none (`ci.yml`, D17). `toast-host-one` and
  `toast-host-long` are 20 points wider and `list-long-names` got its missing names; no limit changed.
- For the chapters (D10): `Swift-UI-Speed.md` has what a view costs. `Swift-UI-WebKit.md` lacks the rules found here:
  the ellipsis of a cut span, long words, breaks around a slash, wrapped text in a column, bullets, the caret's room,
  `content-visibility`, and the baseline that is rounded at its real place.
- CI: macOS jobs that wait about 15 minutes are cancelled. `gh run rerun <run> --failed` starts them all again, once
  the run has ended. A push cancels the run before it, so push rarely.
