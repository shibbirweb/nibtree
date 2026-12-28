# Library gaps the app will meet

From the Open questions of `swift-ui-library/results/part-12.md` to `part-57.md` and from reading `ui/swift` at
`1cc0235e`. The part that closes a gap fixes the component in `ui/swift` first, with its story, its test and, when one
can show it, a scenario. Then it uses it. A gap found later gets the next id.

The brackets hold the state, the library part that reported it, and the part here that closes it.

- G01 (closed in part 11; from part 23): A used `NInput` keeps its text field (`NInputBox`), and a layer that closes
  gives it the keyboard and its selection back. `NSearchField`, both find bars and `NTextArea` too.
- G02 (closed in part 11; from part 32, 33): The first press in a field puts the caret at the pointer and its drag
  selects.
- G03 (closed in part 11; from part 30): A field that gets the keyboard is a text field at once, so Return in a dialog
  submits.
- G04 (closed in part 11; from part 24): `NPopover(textSize: .small)` reaches `NPopupRow` and `NLink`.
- G05 (closed in part 11; from part 24): A press closes only the layers above the one it is in (`NLayers`), and a window
  popover or menu inside a window popover shows.
- G06 (closed in part 9; from part 25): A menu opened by a right click in a window behind
  listens to the wrong window.
- G07 (closed in part 11; from part 12): `NToastStore` has the timers, and VoiceOver reads a new toast.
- G08 (closed in part 28; from part 13, 23; `NRow` closed in part 5, `NToolbar` in part 17): `NRow` and `NToolbar`
  shorten an `NText(truncate:)`, and a toolbar its `NBreadcrumbs`, each in proportion to its width. The web's `giveWay`
  (a text that shortens before the others) is `NText.givesWay()` in an `NRow`, for a repository's path.
- G09 (closed in part 10; from the wiki): `responsive` in `NStack` and `NToolbar`, with
  `hideAt` in `NStack`, `NText`, `NBadge` and `NDivider` and `dotAt` in `NBadge` and `NPill`. `ImageRenderer` draws only
  the first frame, before a bar knows its width, so the scenarios show wide bars and a test shows a narrow one.
- G10 (open; from part 38; closed in part 4): `NAppHeader` is in a real window since part 4, and a test holds the window
  buttons in place. Left, by hand for the owner (milestone 1): moving the window by the header, its double click (once,
  not twice: AppKit's own title bar lies over the header), and full screen.
- G11 (closed in part 10; from part 39): `NAppShell` rounds every banner itself.
- G12 (closed in part 15; from part 20): The drag ghost of `NTree` goes up to the view with `.nibtreePopovers()`, so no
  panel cuts it off. Without such a view it is drawn in the tree, as before.
- G13 (closed in part 16; from part 35): `NTabStrip` takes the Tab key: each tab's name, then its close button, where
  Return and Space press, with a ring. The + after the tabs (`onNew`) takes none yet; nothing uses it before part 58.
- G14 (closed in part 18; from part 37): `NSplitGrid.onFocus` may not hear an AppKit editor that gets the keyboard
  without a click. An `NCodePane` says it itself now, by `onfocus`. A strip takes the keyboard when the environment's
  `nibtreeKeyboardTurn` changes.
- G15 (closed in part 20; from part 50): `NCodeLanguage` has every language of the current app. Kotlin, C#, Swift, Ruby,
  Shell, TOML and Dockerfile are read line by line on `NCodeStream`, as the web's old modes read them.
- G16 (open; from part 50): `NCodeEditor` has no syntax selection, and does not match the names of tags. Several carets,
  the block comment, matching brackets and word completion came in part 21.
- G17 (closed in part 27; from part 29): `NBreadcrumbs.list` hangs the open crumb's `NCrumbPopup` from it over the
  window, also after the bar moved or got narrower, and a press on another crumb does not leave it.
- G18 (open; from part 41; closed in part 35): `NCommitGraph` stops at 24 lanes; `NDataTable` stories never had it as
  their lead.
- G19 (open; from part 34; closed in part 33): After a click on an `NPeekPanel` button, Escape does not close it.
- G20 (open; from part 36; closed in part 58): `NSessionTabs` in a strip too narrow for its sessions differs from the
  web.
- G21 (open; from part 57; closed in part 49, 50): `NTerminal`: emoji are one cell wide; no OSC 8 links, palette
  changes or blinking cursor.
- G22 (open; from part 57; closed in part 50): `NTerminal` has no search in its text for the find bar.
- G23 (open; from part 47; closed in part 54): Nothing in macOS draws Mermaid: `NMarkdownDiagrams.configure` needs a
  drawer.
- G24 (open; from part 48; closed in part 55): `NMarkdownEditor`: no spelling check, no drag of selected text, Copy
  has no HTML.
- G25 (open; from part 42; closed in part 56): `NImageCanvas`: a file that cannot load shows no message, an animated
  image stands still.
- G26 (open; from part 43; closed in part 56): `NMediaView`: a PDF that cannot be read leaves an empty area.
- G27 (open; from part 45, 56; closed in part 49): A hidden `NElementHost` or `NTerminalScreen` still takes its
  stack's gap.
- G28 (open; from part 58; closed in part 68): Text a canvas draws is read by VoiceOver only where the component says
  so.
- G29 (closed in part 28; from part 4): A lazy `NListRegion` had no room between its sections. `roomAbove` on a row
  leaves it, in a lazy region and in a plain one (scenario `list-region-sections`).
- G30 (closed in part 10; from part 8): `NStack` has `wrap`, and an `NEmptyState`
  gives its buttons no more than its own width.
- G31 (closed in part 10; from part 10): `NActivityBar` could not move its icons. It has
  `movable`, `onMove` and `onContextMenu` now. The library, like the web's, has no icon that is off.
- G32 (open; from part 11): The pointer over a field nobody used is an arrow, not the text cursor of the web. SwiftUI
  has a pointer style from macOS 15 on; watching the pointer on every field costs time.
- G33 (part done; from part 11): `NList.onKeyDown` does not hear the keys of an `NInput` or `NSearchField` above the
  list, only a SwiftUI field's: `KeyPress` cannot be made from an AppKit event. The list's own keys work. Since part 13
  `NSearchField.onKey` offers an `NFieldKey` to its owner first, whatever is under it. Since part 25 the
  field of an `NCommandPalette` works the list in its `results` with AppKit's own keys, also with Shift or Command.
  Left: the same for `NInput`, when a screen needs it.
- G34 (part done; from part 11): macOS gives the first field of a new window the keyboard by itself, and a field that
  has it is one being typed in now. The web focuses nothing. The welcome screen's search has the keyboard in both apps
  (part 13), and a window with something to open shows no field before it. Changes has no field yet (part 28). Left:
  its commit box (part 29).
- G35 (open; from part 14): `NTree` knows its rows by a `String`, which takes two spellings of an accent for the same.
  Two files whose names differ only in that, possible on a network or case-sensitive disk, are selected and opened
  together. The app's own rules tell them apart (`PathKey`). `NTabStrip` knows its tabs the same way (part 16).
- G36 (open; from part 15): `NTree` rows cannot be dragged out to Finder. Its drag is a SwiftUI gesture that no other
  app sees; a system drag needs an AppKit drag source under the rows, with the tree as the target of its own drag. The
  current app cannot do it either.
- G37 (closed in part 17): `NCodeEditor` lost its caret, view and undo with its view, and gave its whole text after each
  key. An `NCodeDocument` holds the text and its undo now, says only that it is another one, and compares it without a
  copy. Since part 18 each `NCodePane` of it has the caret and the view.
- G38 (closed in part 20; from part 19): scripts have tags. `js` always reads them and `tsx` is a language of its own,
  in both twins (`NCodeScriptMarkup`). `ts` has none, as in the current app.
- G39 (open; from part 19; look at it in part 31): `NDiffPaneText` lets macOS leave gaps in the layout as the editor
  did, so the rows of a diff with thousands of lines may be drawn in the wrong place. Not measured.
- G40 (open; from part 19): an `NCodeEditor` that is as high as its code leaves no room for a scroll bar under it. The
  web does when a line is too long for the width, and is 10 points higher then. The match scenarios have no such line.
- G42 (closed in part 26): `NStack` has the web's `width`, for columns of rows that line up; `shrink`, `maxHeight`,
  `sticky` and `busy` are still left. `NHighlightText.line()` marks what matches (`mark`) and has the font of code.
- G43 (closed in part 26): a field in the `replace` row of `NCommandPalette` had none of its keys heard. `onkeydown`
  hears them now, `NCommandPaletteControl.focusField()` gives the palette's own field the keyboard back, and
  `NInput.control(_:)` gives it to an input from outside.
- G41 (open; from part 21; look at it in parts 31 and 40): `NDiffPaneView` and `NMergePaneView` size their text as the
  editor did, with scroll bars of the style macOS is set to. Bars that take room may leave the text too short to scroll.
  `NCodeEditorView` has overlay bars since part 21.

## Likely bugs in the web components, copied so both match

They stay as they are here. The owner decides whether the current app fixes them (README, Open questions). A fix changes
both twins together, in a pull request of its own into `develop`.

- Files from Finder cannot be dropped on the Files panel unless they lie in the workspace: `file_copy` refuses the
  others, though `File-Operations.md` promises them. The command `file_copy_in` of part 15 takes them (part 15).
- When the core cannot say which files exist, no tab opens again, and leaving the workspace then forgets the saved tabs
  (`restoreTabs` and `saveTabSession` in `repo.svelte.ts`; part 16 keeps them).
- `files_exist` looks at 64 paths only: of a split session with more tabs, the ones after that do not come back
  (part 16 asks several times).
- A renamed file counts as a closed tab under its old path, so Reopen Closed Tab is on without anything to reopen
  (`applyGroups` in `repo.svelte.ts`).
- A double click in `MergeFrame` sets a half, not even thirds (part 54).
- An inline `DiffFrame` gives its label and find bar only half of the width (part 51).
- `MarkdownPreview` drops a table column's alignment (part 47); a nested list has 16 points under it (part 46).
- `MediaCompare` does not fit a large image that is on one side only (part 44).
- `PatchView` has an empty line before its note, and `ListBox` may squash rows before it scrolls (part 58).
- `MergeView` does not show a new `result` set from outside (part 55).
- After Split Right the strip of the left group stays where it was scrolled to, so its own tab may be out of sight: both
  `TabStrip`s bring a tab into view only when another one becomes active (read in the code of the web, part 20).
- The sign "…" of a fold has CodeMirror's own gray, a white box in the dark themes: its base theme wins over
  `foldGutterTheme` in `panelThemes.ts`, so the tokens `editorFold.placeholder*` do nothing (seen in part 23).
- Replace with a pattern writes the word "undefined" into the text for a group that took part in nothing: `(a)|b` with
  `$1` on "b" (`getReplacement` of `@codemirror/search`). The native app puts in nothing (part 24).
- With a pattern that has `\s`, `\W`, `\D`, `\n` or `[^`, Exclude or Words stops the search: nothing is found or
  replaced after the first match that does not count (`MultilineRegExpCursor`, read in the code). Some empty matches
  are missing there too, which the fixture shows (part 24).
- Find Next takes the caret for the start of a line in such a pattern, and Find Previous takes it for the end of one, so
  they go to places that the counter does not count (read in the code, part 24).
- Without Match Case "ΟΔΟΣ" is not found in its own text, as the search is written with a last sigma (read in the code,
  part 24).
- In a text over 200,000 characters "12 replaced" goes away after 120 ms, as the count comes later (read in the code,
  part 24).
- Go to File may say "No files match" though some do, until another letter is typed. The core gives up on a query once
  a newer one is there and answers it with nothing, marked as done, and two calls may reach it in the other order:
  then the last one is given up (`search_index` in `file_search.rs`, `#queryFiles`). Likely the same for symbols,
  whose code looks alike. The native app asks one after the other (part 25).
- With Auto save on "when the editor is left", a leave while the save before still runs saves nothing, and nothing asks
  again: what was typed since then stays unsaved until the next leave (`fileSave.svelte.ts`). The native app asks once
  more when that save has ended (part 26).
- Replace in Files writes a file with unsaved edits when its tab spells the path in another way than the search does, in
  other upper and lower case or through a linked folder: the core compared them as text. Repaired in the core for both
  apps (`replace.rs`, part 26). The current app also skips the unsaved files of its own window only.
- Git took the names of files as patterns: Discard of `[id].ts` also threw away the changes of `i.ts`, and nothing worked
  on a name that begins with `:`. Repaired in the core for both apps (part 28).
- Discarding an untracked link that leads nowhere said "Changes discarded" and left it. Repaired in the core (part 28).
- Discard sends what the list held when the question opened: a file that was committed or staged meanwhile is deleted
  from the disk (`mutations.ts`, read in the code). The native app looks at the status again after the yes (part 28).
- Discard all sends submodules too, though their rows have no Discard: `git restore` does nothing to them, but the
  question counts them (`RepoSection.svelte`, read in the code). The native app leaves them out (part 28).
- A submenu of a menu at the window's right edge lies over its own menu, and one opened with the Right key from a menu
  that a click opened has no lit item, so Return does nothing until Down (`Menu.svelte`, seen in part 28). The native
  menu does the same.
