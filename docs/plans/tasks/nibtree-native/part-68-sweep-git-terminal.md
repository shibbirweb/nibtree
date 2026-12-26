# Part 68: Sweep: git, merge, terminal, the rest and VoiceOver

## Goal

The same for parts 28 to 51 and 58 to 64, and the app used with the keyboard only and with VoiceOver.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-67.md`.
- `library-gaps.md`: G28.
- `docs/plans/swiftui-stabilization.md` in the owner's checkout (`/Users/shibbir/Personal/git-merger`), section 4.
- The check lists and "not checked" lines of the results files of parts 28 to 51 and 58 to 64 (search for them, do not
  read the files whole).

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- The first try called stages done after one clean scenario, and the owner found the bugs. This part looks for them
  first.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch (`ci.md`, "How a part goes").
2. Collect every line that is not checked, and every difference listed, into `sweep.md`, one row each.
3. Drive the built app through them in job A with scenes on the messy demo; compare with the current app's picture.
4. Go through the main tasks with the keyboard only, and read the accessibility tree of each screen in a test: every
   control has a name (G28).
5. Fix what differs, each with the check that would have caught it. Clean stop point: after each area of `sweep.md`.
6. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file.

## Done when

- Tests: A new test or scene for every bug fixed here.
- Edge cases tried on the messy demo, each marked checked or not in the results file: Everything in `sweep.md`; what
  no machine can try goes to the owner's list.
- Every job named under Known facts passes on the PR's last commit.
- G28: closed in `library-gaps.md`, or its rest listed there.

## Review before ending

- Read the diff once against this file's steps.
- Compare two results with the log they came from.
- Try by hand (in the results file, for the owner): The rows of `sweep.md` marked "by hand".
- Do not tick README Status: the advisor does after the merge.
