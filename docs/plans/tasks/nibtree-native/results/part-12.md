# Part 12 results: dialogs, toasts, notifications and the status bar

## Check list

"Kit" is a test of `native/Kit` (job K, Linux). "Window" is a test with a real window in `native/App` (job A) and
"library" one of `ui/swift` (job L): both need macOS, which ran in part 13. A line that is still open says why.

Messages:

- [x] What goes well or wrong is kept in a list, newest first, at most 200: kit.
- [x] The words of fetch, pull, push, publish, tags, sync, commit, Continue and Abort: kit, every web case.
- [x] Do Not Disturb lets only errors pop up; nothing does while the panel is shown: kit.
- [x] A dot marks what came since the last look; opening the panel reads all: kit.
- [x] A link runs once, and goes after 2 minutes, or 30 with a check: kit.
- [x] A status that cannot be read, again and again, is told once until it works again: kit.
- [x] A toast and an entry for each message; a link goes from both: window (`WindowMessagesTests`).
- [x] 20 toasts at once: four show, the list has 20: window.
- [x] A git error of 200 lines in the toast and in the list: window; scenes `toasts`, `notifications` (40 lines).
- [x] The panel opens from the menu, and from the last session: window, scene `notifications`.
- [ ] It opens from the bell and from the bar's icon: not checked, by hand.
- [ ] The x of a message, Clear All, Hide, a detail that scrolls: not checked, by hand.

Questions:

- [x] Two asked at once are shown one after the other, each with its own answer; a double click answers once: kit.
- [x] A window that closes answers all that wait with "cancelled": kit.
- [x] A prompt with its check, second field and checkbox; spaces around a text go: kit.
- [x] Return confirms and Escape cancels: library (`DialogTests`); trying it by hand is left.
- [x] A prompt opens with the named part selected: library (`InputWindowTests`).
- [x] The window says that a question is open, which rests the menu bar: window.

Status bar:

- [x] The repository, or the selected change's with Auto; the sync's words; the picker's lines: kit, every web case.
- [x] The bug report has the version and the system, also with "+" and é: kit.
- [x] The picker turns Auto off and on; the star's command, the bug menu and Help open their pages: window, with a
  browser of the test's own.
- [x] Order, words, colors and room of the items: scenes, beside the current app (but Keep Awake and memory).

For every screen: long text (scenes `toasts`, `dialog-confirm`), empty (`notifications-empty`), several repositories
(`repository-picker`), light and dark (every scene), non-ASCII text (kit, `repository-picker`): drawn by both
apps on macOS and compared in part 13 (run 51878672870), which also put right what was found. A small window with a
question open: not checked, by hand.

Compared with the current app's source: the labels Do Not Disturb, Clear All and Select a Repository are the same, and
so are the keys Escape (cancels), Return (confirms) and Cmd+Return (submits).

## Done

- Kit: `GitReport`, `GitOutputText`, `NotificationList`, `NotificationStore`, `RowSync`, `RepoPicks`, `ProjectLinks`,
  the questions (`DialogQuestion.swift`) and `WindowDialogs`, `WorkspaceStore+Screen`.
- App: `WindowMessages`, `NotificationsPanel`, `DialogHost`, `MainStatusBar`, `HelpLink`, `MainWindow+Messages`.
- Library: `NDialog.submitsOnReturn()` and `NInput.selecting(_:)`. They are methods, as the web has them outside of the
  components (`autofocus` on a button, `setSelectionRange`).
- Commands `viewNotifications`, `viewDoNotDisturb`, `helpReportBug` and `helpRequestFeature`.
- Scenes `notifications`, `notifications-empty`, `toasts`, `dialog-confirm`, `dialog-prompt`, `repository-picker`.

## Where each error goes

| `WorkspaceProblem.Source` | Current app | Here |
|---|---|---|
| `opening`, `adding`, `workspaceFile`, `newWindow` | toast each time | toast and entry each time |
| `missingFolders` | toast, as news | the same |
| `action` | toast each time, with the repository | the same |
| `status` | toast for the active repository only, at each read | for the active one, once until it works again |
| `branches`, `scanning`, `watching` | toast each time | once until it works again |
| `events` | nothing is said | banner, as before |
| `SettingsProblem` (no `WorkspaceProblem`) | toast, and a notice in the settings | banner until part 52 has them |

## Differences from the current app

- Two questions at once wait in a line; there the first one is dropped and never answered.
- Auto is remembered, for each window; there a restart forgets it.
- A background error is told once until it works again; there each read tells it.
- With Auto, a repository picked in the header stays until the screen shows another one. There it also goes back when
  the list of repositories changes.
- "Could not open the browser" shows the address, as macOS gives no reason.
- The current app writes two spaces between the parts of a repository's line in the picker, and its page shows one. One
  is written here, as the native text would show both.
- Buttons take no keyboard focus, so Return confirms wherever Tab went, and Space does nothing. In the web, Return on a
  focused Cancel cancels.

## Left

- The clicks on branch, sync, changes and conflicts: parts 38, 30, 37 and 39. They have no `action` until then.
- A file outside every repository says "No repository" already; no file can be opened before part 17.
- `SettingsProblem` as a toast: part 52, with its notice.
- "A remembered choice" of step 2 is not in the current app: left out, as the Code section says.

## Decisions

- `WindowDialogs` is in the kit, not in the app as the Code section has it: it needs no SwiftUI, and there Linux tests
  the line and that every question is answered. Its name is the same.
- The status bar's sync is dimmed while git works or a merge is stopped, as the current app's picture shows. The other
  items without an action are not dimmed.
- `ScreenContent` has the kinds of tabs as cases. The web reads them from a tab's path; part 16 gives them.
- The current app's messages and questions in a scene come from its own stores, found among the modules that the page
  has loaded (`webMessages.ts`): `src/` has no door for it, and a real failed push would have other words each time.

## By hand

- Make a git error (part 30 brings the first command; until then open a folder, delete it in Finder and come back to
  the window) and read it as a toast, in the panel and on the bell's count.
- Tab through a prompt with a second field; Return in the second field makes a new line.
- With VoiceOver: a toast, a question and the bell.
- The bug button's menu opens above the button, also after the window changed its size.

## Open questions

- None.

## CI runs

| Run | Commit | Job | Result |
|---|---|---|---|
| 51866487266 | `feat` commit | K | a test did not compile, fixed |
| 51866487266 | `feat` commit | S | passed: the current app draws the six new scenes too |
| 51867403120 | `fix` commit | K | passed: 309 tests in 50 suites |
| 51868388066 | last commit | L | passed (read in part 13) |
| 51868388066 | last commit | A | cancelled: no macOS runner took it; part 13's job A builds and tests the same code |

This part ended before job A compiled its app code. Part 13 did that: jobs A, L and P passed on its commit `1524932f`
(run 51878672870), and the lines above are ticked from it. What they showed is in `part-13.md`, under CI runs.
