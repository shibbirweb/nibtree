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

To be written just before this part starts.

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
