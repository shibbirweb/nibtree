# Part 11 results: fields, popovers and dialogs in real use

## Check list

"Window" is a test in `Windowed` of `ui/swift`: a real window on macOS (job L), whose events the test sends to it.
"Rule" is a test without a window (job L). "Scenario" is a picture matched with the web (job L).

- [x] The first click in a field puts the caret at the pointer; a drag that starts with it selects: window.
- [x] A field that was used stays when the keyboard goes: window.
- [x] A dialog that closes gives the keyboard and the selection back to the field before it: window.
- [x] The text does not move when typing starts: window (its left edge and baseline); a focused input: scenario.
- [x] Return in a dialog's first field submits: window. In a pick list it picks, and the arrows move: window.
- [x] Undo is the field's own and does not touch the window's: window.
- [x] Pasted lines become one line: window.
- [x] Return and Escape while an input method composes stay with it: window.
- [x] Tab goes to the next field and selects its text; Tab leaves a text area: window.
- [x] A click in a text area puts the caret there: window.
- [x] Escape clears a dialog's filter first, then closes the dialog: window.
- [x] A press in an inner popover keeps the outer one; one in the outer closes the inner; one beside closes
  both: window.
- [x] Escape with a menu over a dialog over a popover closes one at a time: window.
- [x] A popover that floats over the window opens one that does too: window.
- [x] Small text of a popover reaches its rows and links: rule, scenario.
- [x] A toast goes after its time, waits under the pointer, at most four, an action closes it: rule, on a clock the test
  moves.
- [ ] VoiceOver reads a new toast: rule for the words and for when; hearing it: by hand.
- [ ] Accents by holding a key, and the emoji panel at the caret: by hand, no test can hold a key.
- [ ] Double click selects the word: by hand.
- [x] The scenes of the app are drawn on both sides: job P, 90 to 99 % as they are not finished. Compared with the
  numbers of before this part: 33 of 34 are equal, one is 0.01 points better (corrected in part 12).
- [ ] A click in a field that was used and left: by hand. AppKit follows the pointer in a loop of its own then, which no
  test can run without an app.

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
- `ui/swift/scripts/test-ci.sh`: the library job fails when its tests crash or hang, and shows where.
- `NInput(autofocus:)`, scenarios `input-focused` and `popover-small-rows`.

## Differences from the current app

- Ctrl+N and Ctrl+P in an `NPickList` filter do nothing, as there; in a list driven by a field they move, as there.
- A press on the magnifier of an `NSearchField` focuses it; there it does nothing (as before this part).

## Left

- G32, G33 and G34 are new (`library-gaps.md`). `NCommandPalette` and `NCrumbPopup` keep SwiftUI's own text field: they
  have
  it
  from their first frame to their last, so nothing takes it away, and their keys come from a watch.
- G19, Escape after a click in `NPeekPanel`: not closed by `NLayers`, as a peek is no layer over the window. Part 33.

## Parts 9 and 10 on macOS

Both jobs of pull request 283 passed when they got a runner (run 51846771759), with nothing to fix.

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
- Click in a used field after another one, drag in it, and double click a word.
- Leave the pointer on a toast, then move it away. With VoiceOver on, press "Show again".

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51850028222 | first ready push | A, P | passed: 263 kit tests, 30 app tests, the pictures |
| 51850028222, 51853636497 | first two | L | hung: the tests' window sent a release too late |
| 51854793873 | `f49cef2b` | L | shown as passed, but its tests had crashed; the 155 scenarios did match |
| 51859630170 | `8adb786b` | L | 756 of 758 passed; undo did not reach the binding, a real bug, fixed |

The run of the last commit (`41682ad7`) is on pull request 284, run 51861558887: C, K, F, W and L passed. Job A was
dropped with "not acquired by Runner" on 2026-12-25 at 23:45 UTC, so it never ran on that commit. GitHub does not restart
it while job P of the same run still waits: `gh run rerun 51861558887 --failed` once P has ended. Both had passed on
`f49cef2b`, and job A of part 12's pull request 285 builds and tests the same code.
