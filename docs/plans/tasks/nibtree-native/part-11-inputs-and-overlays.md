# Part 11: Fields, popovers and dialogs in real use

## Goal

The library gaps every screen meets, closed before the screens need them: fields that take a click and give the focus
back, nested popovers, toast timers. Library work and its tests; no new screen.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-10.md`.
- `library-gaps.md`: G01, G02, G03, G04, G05, G07.
- `library-gaps.md`: G01 to G05 and G07.
- `docs/plans/tasks/swift-ui-library/results/part-12.md`, `part-23.md`, `part-24.md`, `part-30.md`.
- `ui/web/src/lib/logic/toastModel.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `NInput` shows a canvas at rest and a text field while it is edited; that is why the focus, the caret and Return
  behave differently from the web.
- These need a key window. Tests in `ui/swift` nest such suites in `Windowed`, since two at once steal the focus.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

Read 2026-12-26 at part 10's end. Names are fixed; what is inside may change when the compiler says so.

- **First:** the app code of parts 9 and 10 was not compiled on macOS when they merged. Read jobs A, L and P of part
  10's PR 283, fix what they show in a commit of its own, and write it into `results/part-09.md` and `part-10.md`.
- **This part is different from D18: it is merged only after job L passed on its last commit.** Focus, the caret and
  popovers need a key window, which only macOS has, so Linux proves next to nothing here. So go to ready early, push
  rarely (each push drops the macOS job from the queue), and while it waits read your code again instead of pushing.
- `NInput` (G01 to G03). Today a canvas at rest becomes SwiftUI's `TextField` on a click and goes away with the focus.
  Wanted: the canvas stays what a field costs while nobody used it (a settings page has dozens, and the speed rule is
  measured on them), and from the first click or key on it is one AppKit field that stays, `NInputBox`
  (`NSViewRepresentable` over an `NSTextField`), until the view goes.
  - The press that makes it also puts the caret: hand its point to the field editor (`characterIndexForInsertion`), and
    let a drag go on selecting. A double click selects the word. Tab into it selects everything, as in WebKit.
  - It never gives its text away: a layer that closes calls `makeFirstResponder` on the field that had it, with its
    selection. `NPopover`, `NDialog`, `NMenu` and `NPeekPanel` restore the focus through one helper. Look at how each
    does it now, and leave one way.
  - Return: in an `NDialog` with `enterSubmits` it submits, at rest and while typing; in `NPickList` it picks
    (`passingReturn` goes away if nothing needs it any more); else nothing. While an input method is composing, Return
    and Escape belong to it (`hasMarkedText`).
  - Undo is the field's own. Accents by holding a key, and the emoji panel, open at the caret.
  - The look must not change by a pixel between rest and typing: the same scenarios, plus one focused.
- `NFindBar`, `NFloatingFindBar`, `NSearchField`, `NRenameField` and `NTextArea`: use the same field where they have one
  of their own, if that makes less code; if one does not fit, say why in the results file.
- G04: the text size of a popover reaches `NPopupRow` and `NLink` through the environment, as CSS inherits it.
- G05: a press closes only the layers above the one it is in. `NPopoverWatch`, `NMenuWatch` and `NDialog` each have an
  event monitor of their own: put the open layers of a window into one stack, `NLayers`, that knows their order and
  frames and answers presses and Escape, so that Escape closes the top one only: a menu over a dialog over a popover.
  G19 (Escape after a click in `NPeekPanel`, part 33) may be closed by it: try it.
- G07: `NToastStore` in the library as `toast.svelte.ts` without its history, which is part 12's (a hook, `onShow`):
  `MAX_TOASTS` 4, the times of `toastTimeout`, 2.5 seconds after the pointer left, an action closes its toast. The clock
  is given from outside, so that tests do not wait. VoiceOver announces the kind's name, title and detail
  (`AccessibilityNotification.Announcement`), an error with high priority.
- The kit has a door for messages since part 8 (`onNote`): do not connect it here, that is part 12.
- Tests of focus go into `Windowed`. Never post events to the system: send them to the test's window
  (`NSWindow.sendEvent`).
- No scene is new. The scenes of the app must match as before.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Fix the field first (G01 to G03): one text field that stays once it was used, the caret at the pointer, Return
   submits.
3. Fix the popovers (G04, G05).
4. Add the toast store with its timers, pause on hover and VoiceOver announcements (G07).
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: In `NibtreeUITests`: the focus comes back after a layer closes, Return in a dialog's first field submits, a
  press in an inner popover keeps the outer one, a toast goes after its time and waits under the pointer.
- Tests: The scenarios of every changed component still match.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Escape with a menu over a dialog
  over a popover; Input methods and accents by holding a key; Tab order in a dialog.
- Every job named under Known facts passes on the PR's last commit.
- G01, G02, G03, G04, G05, G07: closed in `library-gaps.md`, or each one's rest listed there.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): The changed stories, from the showcase the results file names.
- Do not tick README Status: the advisor does after the merge.
