# How a part goes, and which checks run when

## How a part goes

1. The advisor has made the worktree `/Users/shibbir/prefetch/git-merger/native-<slug>` with the part's branch, from the
   head of the plan branch. Work only there.
2. Write the check list first, in `results/part-NN.md`: from the user pages the part names, one line for each thing a
   person does, plus the edge cases of the part file and these for every screen: long and empty text, many items,
   several repositories, a file outside the active one, a small window, scrolling, light and dark, a change on disk
   meanwhile, non-ASCII text, keys pressed past both ends.
3. Rules and models go into `native/Kit`, with every case of the web `*.test.ts` file they come from. Then the screens
   go into `native/App`. A missing or wrong component is fixed in `ui/swift` first.
4. Add the part's scenes (from part 5 on) for the clean demo and the messy one.
5. Send it through CI as below. Then merge the plan branch into the part branch and resolve conflicts.
6. Finish `results/part-NN.md`, `features.md` and `library-gaps.md` in the same branch, and stop.

macOS runners are scarce, so Linux and Windows gate a merge. macOS runs once they are green, and nobody waits for it.

## How a part's pull request uses them

1. Open the part's PR as a **draft**. Each push to a draft runs only the Linux and Windows jobs below.
2. When they are green, mark it ready (`gh pr ready`). That starts the macOS jobs. The part does **not** wait for them:
   it lists in its results what only macOS can prove as not checked yet, and ends. (The owner's rule, 2026-12-25.)
3. The advisor merges on green Linux and Windows jobs. It reads the macOS run when it arrives and brings a failure to
   the next part, which fixes it first.
4. A push cancels the run before it, queued macOS jobs too, so put everything left into one push.
5. When kit code needs more than one fix, turn the PR back into a draft (`gh pr ready --undo`) until Linux is green.

Into a pipe the Swift tests write in blocks: the log of a run that is ended lacks its last lines. To see which test did
not end, give them a terminal (`script`), as `native-core-hang.yml` in commit `cd6df96d` does.

A macOS job dropped with "not acquired by Runner" is run again (`gh run rerun <run> --failed`), not fixed.

## Jobs of `.github/workflows/native.yml` (made in part 1)

- **C**, Changes: which areas the PR touches, by the lists in `scripts/ciAreas.ts`. A job that is skipped has none of
  its files in the PR. Runner: Linux. Runs: Always.
- **K**, Native kit: builds the core, makes the messy demo, builds and tests `native/Kit`. Runner: Linux. Runs:
  `native/Kit`, `native/scripts` or `src-tauri` changed, on drafts too.
- **A**, Native app: builds the core, the kit and the app (warnings are errors), tests the kit on the messy demo and
  the app, draws the scenes (`nibtree-native-window`), keeps the app as an artifact. A failed test does not stop the
  steps after it. Then it starts the packed app in the background and tries the command line tool on it
  (`native/scripts/check-mcp.sh`, made in part 61). Runner: macOS. Runs: Ready, and `native`,
  `ui/swift` or `src-tauri` changed.
- **S**, Scenes of the current app: draws `native/scenes` with the browser version, to prove that steps and texts are
  right before a Mac is needed. Runner: Linux. Runs: scenes, demo scripts, `src` or `ui/web` changed, on drafts too.
- **L**, Swift UI library: build, tests, stories, and the match of the components touched. Runner: macOS. Runs: Ready,
  and `ui/swift` changed.
- **H**, Code colors: writes what the current app colors in the samples of `ui/swift` (`bun run ui:swift:inks`), tests
  the target `NibtreeCode` against it, and fails when the committed `*.inks.json` are old. They are in the artifact
  `code-inks`, so nobody has to run the script on the laptop. The files `find.*.inks.json` among them hold what the
  current app finds and replaces (`code-find-cases.ts`). Runner: Linux. Runs: `NibtreeCode`, a
  folder `lib/editor` of the current app or `bun.lock` changed, on drafts too (made in part 19).
- **R**, Rust: tests and clippy. Runner: Linux, Windows. Runs: `src-tauri` changed, on drafts too.
- **RM**, Rust: tests and clippy. Runner: macOS. Runs: Ready, and `src-tauri` changed (made in part 2).
- **P**, Screen pictures of both apps side by side: the page `index.html` in the artifact `native-screen-pictures`, and
  the matches as a table in the run's summary. Runner: macOS, after A. Runs: Ready, with the label `native-pictures`.
  The current app's pictures are cached. Give the label before `gh pr ready`: a label alone starts no run.
- L and R stay out of PRs into `develop`, where `ci.yml` runs the same and the full match. L matches the scenarios of
  the components whose own files changed (`scripts/swift-touched.ts`). A changed file that several components share
  (theme, tokens) is only named in a warning on the run: the milestone's full match covers it.
- Until the workflow is in `develop`, GitHub lists it by the name the first try gave this path, `Native app (SwiftUI)`.

`ci.yml` adds, for PRs into the plan branch:

| Code | Job | Runner | Runs when |
|---|---|---|---|
| F | Frontend (check + Vitest), wiki check | Linux | `src`, `ui`, `scripts`, the wiki or fixtures changed |
| W | Windows frontend | Windows | the same but words and `.swift` files |

So a normal part costs **one** macOS job per ready push, two when it also changes `ui/swift`.

The messy demo is `native/scripts/make-messy-demo.sh <empty folder>`. Its head lists what is in it. Jobs K and A pass
its folder to the tests in `NIBTREE_MESSY_DEMO`; without it those tests are skipped, and in CI a test fails then.

## Trying the app through its MCP server

`sh native/scripts/check-mcp.sh <NibtreeNative> <messy demo> [picture.png]` starts the app with a home of its own, both
switches on and a free port, and ends it again. By hand: a home with `.nibtree-native/settings.json` holding
`{"mcpEnabled": true, "cliEnabled": true, "mcpPort": <a free one>}`, then `HOME=<home> NIBTREE_IN_BACKGROUND=1
NibtreeNative <folder>`, and with the same `HOME` `NibtreeNative cli tools`, `cli call <tool> name=value` and
`cli screenshot <file.png>`. With `NIBTREE_IN_BACKGROUND=1` the windows stay behind all others and never take the
keyboard. Never port 48731, which the current app has. The picture is of the window's own views: no button of macOS,
no menu and no sheet is in it.

## Scenes

A scene is `native/scenes/<name>.json`: `demo` (`clean` or `messy`), `folder` in it (left out: the welcome screen, whose
recent things `layout` holds), `width`, `height`, `steps`,
`waitFor` (a text that must be on the screen), `settings` (may be left out: what `settings.json` holds in
both apps), `layout` (may be left out: what `state.json` holds in both; without it the bars and the Changes panel show
and the right side is closed) and `missing` (what the native app does not have there yet, for the
report). Each is drawn light and dark, two pixels for a point. Steps:

- `{"do": "openFolder", "folder": "apps/web"}`, by its path in the demo.
- `{"do": "selectFile", "repository": "apps/web", "path": "src/render.ts", "area": "unstaged"}`.
- `{"do": "openChangeMenu", "repository": "apps/web", "path": "src/render.ts", "area": "unstaged", "x": 320, "y": 420}`:
  a right click on such a row, with the menu at this point of the window in both apps, open in the picture.
- `{"do": "fold", "group": "clean"}`, or with `repository`, or with `repository` and `group`.
- `{"do": "resize", "width": 960, "height": 600}`.
- `{"do": "openFolders", "folders": ["apps/web", "libs/shared"]}`, as one workspace.
- `{"do": "activate", "repository": "packages/ui"}`, by its path in its workspace folder.
- `{"do": "openMenu", "menu": "repository"}`, or `workspace`: the header's menu, open in the picture.
- `{"do": "openShortcuts"}`: Help > Keyboard Shortcuts.
- `{"do": "notify", "kind": "error", "title": "Could not push main", "detail": "...", "source": "web",
  "minutesAgo": 2}`: a message; a toast stays in the picture. `detail`, `source` and `minutesAgo` may be left out.
- `{"do": "confirm", "title": "...", "message": "...", "confirmLabel": "Discard", "danger": true}`: a question, open in
  the picture; `prompt` is one with a text to type (`ScenePrompt`).
- `{"do": "pickRepository"}`: the status bar's list of repositories.
- `{"do": "openWelcomePage", "page": "customize"}`: a page of the welcome screen, also `projects` and `learn`.
- `{"do": "searchProjects", "text": "api"}`: a text in its search field.
- `{"do": "clickFile", "path": "apps/web/src"}`: a click on a row of the Files panel, by its path in the demo. It must be
  drawn for the current app, so near the rows in view; a folder opens or closes. The scene's `layout` shows the panel.
- `{"do": "addFile", "path": "apps/web/a.ts"}`: the same with Cmd, so one more row is selected, or one less: a folder
  that `clickFile` opened is selected too.
- `{"do": "openFileMenu", "path": "apps/web/a.ts", "x": 1120, "y": 300}`: a right click on such a row, with the menu at
  this point of the window in both apps, open in the picture.
- `{"do": "chooseItem", "label": "Rename..."}`: an item of that menu.
- `{"do": "openFiles", "files": ["apps/web/README.md"], "pinned": [], "preview": "apps/web/src/theme.ts"}`: tabs that
  stay, in this order, by their paths in the demo; then the pinned ones, then a single click, which opens the preview
  tab and shows it. `pinned` and `preview` may be left out.
- `{"do": "split", "direction": "right"}`, or `down`: the tab that shows opens in a new group too, which is the focused
  one then.
- `{"do": "typeText", "text": "theme.ts"}`: a text in the question that is open.
- `{"do": "newFile"}`: File > New File, an Untitled tab.
- `{"do": "editText", "text": "one\ntwo\n"}`, or a list of its lines: this text in the editor that shows, in place of its own, not saved. Set
  `rememberUnsaved` to false in the scene's `settings`, or later scenes get the text back.
- `{"do": "showCode", "folds": [7], "rows": 12, "marks": [{"from": 3, "to": 5, "kind": "added"}]}`: presses the
  fold arrows of these lines of the editor that shows, which must be in view, then scrolls until so many rows and half
  of the next one are above it. All may be left out. `marks` are made up and for the native app only, on the strip
  beside its scroll bar.
- `{"do": "find", "text": "item", "regex": true, "replacement": "entry"}`: opens the find bar of the editor that shows
  and looks for a text; with `replacement` the Replace row is open too. `regex` and `replacement` may be left out. The
  fields have no keyboard in the picture.

- `{"do": "openPopup", "popup": "fileSearch", "text": "a-file"}`: opens a popup that searches, also `quickOpen`,
  `recentFiles` or `navigationBar`, and types a text, which may be left out. The field has no keyboard in the picture.

A new step needs both sides: `PictureScene.swift` with `SceneSteps.swift` or `Pictures.swift`, and `scenes.ts` with
`webSteps.ts` in `native/scripts/pictures`. A new text for `waitFor` may need `shownWords` in `SceneSteps.swift`. When a
screen gets something, take its words out of `missing`. The demos come
from `native/scripts/make-demos.sh`, with one date for every commit.

## Milestones

At a milestone the advisor opens a PR from the plan branch into `develop`. It runs **everything**: all of `ci.yml`
(three Rust systems, both frontends, the library with the full match), the macOS app, the browser version, the Windows
installer and the Linux packages. That proves the current app still builds everywhere. Between milestones no such PR is
open, since each merged part would start all of it again. Speed against the web stays off (D9).

## The app as an artifact

- Name `nibtree-native-app`, kept 14 days, from job A of any ready PR and from every milestone.
- It is a zip made by `ditto`, because `upload-artifact` does not keep the bit that makes a file a program.
- Apple Silicon only until part 69. It is signed "ad hoc", so macOS stops a copy downloaded with the browser. `gh`
  leaves no download mark on the file, so its copy opens without a setting. The lines, with the run's number:

  ```sh
  gh run download <run> -n nibtree-native-app -D ~/Downloads/nibtree-native
  ditto -x -k ~/Downloads/nibtree-native/nibtree-native.zip ~/Downloads/nibtree-native
  open ~/Downloads/nibtree-native/"Nibtree Native.app"
  ```

  Part 1 tried the first two on the laptop (signature valid, no download mark); `open` is for the owner. Remove the
  folder before a second download: `gh` does not replace a file.
- It runs beside the current app and never touches `~/.nibtree`.
