# Part 11 results: fields, popovers and dialogs in real use

## Check list

"Window" is a test in `Windowed` of `ui/swift`: a real window on macOS (job L), whose events the test sends to it.
"Rule" is a test without a window (job L). "Scenario" is a picture matched with the web (job L).

- [ ] The first click in a field puts the caret at the pointer; a drag that starts with it selects: window.
- [ ] A field that was used stays when the keyboard goes: window.
- [ ] A dialog that closes gives the keyboard and the selection back to the field before it: window.
- [ ] The text does not move when typing starts: window (its left edge and baseline); a focused input: scenario.
- [ ] Return in a dialog's first field submits: window. In a pick list it picks, and the arrows move: window.
- [ ] Undo is the field's own and does not touch the window's: window.
- [ ] Pasted lines become one line: window.
- [ ] Return and Escape while an input method composes stay with it: window.
- [ ] Tab goes to the next field and selects its text; Tab leaves a text area: window.
- [ ] A click in a text area puts the caret there: window.
- [ ] Escape clears a dialog's filter first, then closes the dialog: window.
- [ ] A press in an inner popover keeps the outer one; one in the outer closes the inner; one beside closes
  both: window.
- [ ] Escape with a menu over a dialog over a popover closes one at a time: window.
- [ ] A popover that floats over the window opens one that does too: window.
- [ ] Small text of a popover reaches its rows and links: rule, scenario.
- [ ] A toast goes after its time, waits under the pointer, at most four, an action closes it: rule, on a clock the test
  moves.
- [ ] VoiceOver reads a new toast: rule for the words and for when; hearing it: by hand.
- [ ] Accents by holding a key, and the emoji panel at the caret: by hand, no test can hold a key.
- [ ] Double click selects the word: by hand.
- [ ] The scenes of the app match as before: job P.

## Done

- `NInputBox` (`NInputBox`, `NInputBoxField`, `NInputHand`, `NInputUse` in `ui/swift/Sources/NibtreeUI/Layout`): one
  AppKit
  field for `NInput`, `NSearchField`, `NRenameField`, `NFindBar` and `NFloatingFindBar`. The canvas draws the box, the
  placeholder and the text at rest; the field only the text being typed. A field nobody used is still one canvas.
- `NTextAreaBox`: the same for `NTextArea`, with a text view, as a text field has one line.
- `NLayers` in place of `NOpenLayers`: one monitor for the keys and presses of all open layers. Dialogs and popovers
  know
  the window they are in, not only the one in front.
- `NWindowLayerFocus` is the one way back for the keyboard, with a field's selection. Menus never take it.
- `NToastStore` in `Logic`, on an `NToastClock`. `onShow` is the door for the history of part 12.
- `NInput(autofocus:)`, scenarios `input-focused` and `popover-small-rows`.

## Differences from the current app

- Ctrl+N and Ctrl+P in an `NPickList` filter do nothing, as there; in a list driven by a field they move, as there.
- A press on the magnifier of an `NSearchField` focuses it; there it does nothing (as before this part).

## Left

- G32 and G33 are new (`library-gaps.md`). `NCommandPalette` and `NCrumbPopup` keep SwiftUI's own text field: they have
  it
  from their first frame to their last, so nothing takes it away, and their keys come from a watch.
- G19, Escape after a click in `NPeekPanel`: not closed by `NLayers`, as a peek is no layer over the window. Part 33.

## Decisions

- The field's text is drawn by the canvas at rest also after it was used, so that rest looks the same always. A text
  area's
  is not: it may be scrolled.
- VoiceOver announcements go through `NSAccessibility.post`, which is what `AccessibilityNotification` calls.

## By hand

From the showcase (`bun run ui:swift`), stories Input, Popover, Dialog, PickList, FindBar, TextArea and ToastHost:

- Hold "e" in an input: the accents open at the caret. Ctrl+Cmd+Space: so does the emoji panel.
- Double click a word in a field nobody used yet; click above and under its text.
- Type with a Japanese or Chinese input method in the password dialog, and press Return and Escape while it composes.
- Open Commit Options, type in Author, press Escape: the keyboard goes back.
- Leave the pointer on a toast, then move it away. With VoiceOver on, press "Show again".

## Open questions

- None.
