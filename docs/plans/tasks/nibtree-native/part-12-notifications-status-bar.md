# Part 12: Dialogs, toasts, notifications and the status bar

## Goal

The app's own doors to the user: confirm and message dialogs, toasts, the notifications panel, and the status bar with
its items.

Features finished here: `notifications`, `status-bar`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-11.md`.
- What it must do, in `docs/wiki/`: `usage/Notifications.md`, `developer/How-Notifications-Work.md`,
  `usage/Status-Bar-and-Help.md`, `developer/How-the-Status-Bar-Works.md`.
- `src/lib/ui/dialog.svelte.ts`, `DialogHost.svelte`, `toast.svelte.ts`.
- `src/lib/notifications/`.
- `src/lib/views/StatusBar.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Components it is made of: `NDialog`, `NToastHost`, `NNotification`, `NStatusBar`, `NStatusItem`, `NPopover`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Write `Dialogs` (`confirm`, `message`, `danger`, a remembered choice) and `Toasts` over the library's store.
3. Port the git report: which results become a toast, a notification or both.
4. Build the bell, the panel and the status bar; items of later parts appear with their part.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.

## Done when

- Tests: `GitReportTests`, `NotificationModelTests` from the web tests; two dialogs asked at once are shown one after
  the other.
- Edge cases tried on the messy demo, each marked checked or not in the results file: A git error of 200 lines; 20
  toasts at once; A dialog in a window that is closed; The help links open in the browser.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Make a git error and read it in all three places.
- Do not tick README Status: the advisor does after the merge.
