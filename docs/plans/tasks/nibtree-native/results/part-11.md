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
- [ ] A press in an inner popover keeps the outer one; one in the outer closes the inner; one beside closes both: window.
- [ ] Escape with a menu over a dialog over a popover closes one at a time: window.
- [ ] A popover that floats over the window opens one that does too: window.
- [ ] Small text of a popover reaches its rows and links: rule, scenario.
- [ ] A toast goes after its time, waits under the pointer, at most four, an action closes it: rule, on a clock the test
  moves.
- [ ] VoiceOver reads a new toast: rule for the words and for when; hearing it: by hand.
- [ ] Accents by holding a key, and the emoji panel at the caret: by hand, no test can hold a key.
- [ ] Double click selects the word: by hand.
- [ ] The scenes of the app match as before: job P.
