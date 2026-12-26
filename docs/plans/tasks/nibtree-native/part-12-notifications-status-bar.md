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

Read 2026-12-26 at part 11's end. Names are fixed; what is inside may change when the compiler says so.

- **First:** job A (and P) of part 11's PR 284 had not run on its last commit when it merged; both passed on `f49cef2b`.
  Read them, restart what was dropped without a runner, fix what they show in a commit of its own, and write it into
  `results/part-11.md`. Correct there too: the picture numbers were compared, 33 of 34 equal, one 0.01 points better.
- D18 holds again: Linux and Windows gate the merge. Make the PR ready early and do not wait idle for macOS.
- Kit, `Rules/`: `GitReport` (`gitReport.ts`) and `NotificationList` (`notificationModel.ts`: 200 entries, 2 and 30
  minutes for a button, `shouldPopUp`, `bellTitle`), pure, with every case of the two web tests. `RepoPicks` from
  `repoSelection.ts` (`repoPickItems`, `screenRepo`) and `RowSync` from `changes/sync.ts` (badge and tooltip).
- Kit, `Stores/NotificationStore`: `notifications.svelte.ts`, one per window, never saved. The kit cannot see the
  library, so it has its own kinds and entry; the clock comes from outside, as in `NToastClock`.
- App, `WindowMessages`: joins the store with the library's `NToastStore`. One door, `show(kind, title, detail, action,
  source)`: it records first, then `shouldPopUp` decides about the toast (`onShow`). A link runs once, from the toast or
  from the list, and then goes from both. Connect `WorkspaceStore.onNote` to it; `WorkspaceNote` gets `warning` and
  `error` if that makes less code than a second door.
- **Errors:** until now they went to the banner of part 4. Go through `WorkspaceProblem.Source` one by one beside the
  current app: what is a toast there becomes a toast and an entry here, and its banner goes. What the current app shows
  as a standing notice, or what lasts until it works again and has no toast there, stays a banner. Write the table into
  the results file. An error that repeats (a status read every few seconds) must not fill the list.
- App, `WindowDialogs` with `DialogHost` over the shell, below the toasts: `confirm`, `prompt`, `choose` and `pick` as
  `dialog.svelte.ts`, each `async`. `prompt` has the second field, the checkbox, `validate` and the selected part of its
  text, as parts 15, 29 and 37 need them. Two asked at once wait in a line; the current app drops the first one without
  an answer, so write that down as a difference. A window that closes answers all that wait with "cancelled": nothing
  may hang, and a continuation is resumed exactly once.
- The confirm button has the keyboard when it opens (`autofocus` there), so Return confirms and Escape cancels. The
  "remembered choice" of step 2 does not exist in `dialog.svelte.ts`: leave it out unless you find it elsewhere.
- `MainWindow.isDialogOpen` is true for these dialogs too, so that the menu bar and its keys rest as in the current app.
- Status bar, `MainStatusBar`, in the order and with the words of `StatusBar.svelte`:
  - The repository opens the picker, with Auto. `WindowState.followsOpenTab` reads `activeRepoAuto` of `state.json`
    already; the owner's list (Q10) says the current app forgets it at a restart. Here it is written too. With no tabs
    yet, the screen's repository is the selected file's.
  - Branch, sync, changes and conflicts show with their tooltips, but do nothing until parts 38, 30, 37 and 39: no
    `action`, and not dimmed, so that the pictures match. The running work (`store.busy`) with its spinner is real now.
  - The bell with its badge, the star, and the bug button with its menu of two. `helpReportBug` and `helpRequestFeature`
    come here from part 63 with it (`bugReportUrl` in `releases.ts`, with the version and the system).
  - Not here: caret and language (17), auto fetch (30), AI (58, 59), updates (63), memory (64). Name them in `missing`.
- The panel, `NotificationsPanel` in `PanelContent`: rows, the dot of `fresh`, Do Not Disturb, Clear All, Hide. While it
  is shown nothing pops up and what arrives is read. Follow the window's state for that, not the button, as the panel
  also opens from the menu, the bar and the last session.
- Commands `viewNotifications` and `viewDoNotDisturb` leave `CommandId.waiting`. The activity bar's bell gets its badge.
- Links that a test opens: `HelpLink.open` goes through a closure the test replaces. No test opens a browser.
- Scenes, each in both apps, with new steps in `PictureScene` and `webSteps.ts`: `notifications` (one of each kind, one
  with a long git error), `notifications-empty`, `toasts` (four, the oldest closed early), `dialog-confirm` (danger),
  `dialog-prompt`, `repository-picker`. Times such as "2 min ago" must be the same in both: give the entries their time.
  A toast must not go while the picture is taken.
- `workspaces` in `features.md`: tick off what the picker finishes.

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
