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

macOS runners are scarce, so Linux does what it can first and macOS runs once the Linux jobs are green.

## How a part's pull request uses them

1. Open the part's PR as a **draft**. Each push to a draft runs only the Linux and Windows jobs below.
2. When they are green, mark it ready (`gh pr ready`). That starts the macOS jobs. Every push after that runs them too,
   and cancels the run before it, so read the whole log and fix everything it shows before pushing again.
3. When kit code needs more than one fix, turn the PR back into a draft (`gh pr ready --undo`) until Linux is green.

A macOS job dropped with "not acquired by Runner" is run again (`gh run rerun <run> --failed`), not fixed.

## Jobs of `.github/workflows/native.yml` (made in part 1)

- **C**, Changes: which folders the PR touches. Runner: Linux. Runs: Always.
- **K**, Native kit: builds the core, builds and tests `native/Kit`. Runner: Linux. Runs: Always, on drafts too.
- **A**, Native app: builds the core and the app (warnings are errors), tests, pictures, the app as an artifact.
  Runner: macOS. Runs: Every part, once ready.
- **L**, Swift UI library: build, tests, stories, and the match of the components touched. Runner: macOS. Runs: Ready,
  and `ui/swift` changed.
- **R**, Rust: tests and clippy. Runner: Linux, Windows. Runs: `src-tauri` changed, on drafts too.
- **RM**, Rust: tests and clippy. Runner: macOS. Runs: Ready, and `src-tauri` changed.
- **P**, Screen pictures of the current app, beside the native ones. Runner: macOS. Runs: Label `native-pictures`; the
  pictures are cached.

`ci.yml` adds, for PRs into the plan branch:

| Code | Job | Runner | Runs when |
|---|---|---|---|
| F | Frontend (check + Vitest), wiki check | Linux | Always |
| W | Windows frontend | Windows | Always |

So a normal part costs **one** macOS job per ready push, two when it also changes `ui/swift`.

## Milestones

At a milestone the advisor opens a PR from the plan branch into `develop`. It runs **everything**: all of `ci.yml`
(three Rust systems, both frontends, the library with the full match), the macOS app, the browser version, the Windows
installer and the Linux packages. That proves the current app still builds everywhere. Between milestones no such PR is
open, since each merged part would start all of it again. Speed against the web stays off (D9).

## The app as an artifact

- Name `nibtree-native-app`, kept 14 days, from job A of any ready PR and from every milestone.
- It is a zip made by `ditto`, because `upload-artifact` does not keep the bit that makes a file a program.
- Apple Silicon only until part 69. It is signed "ad hoc", so macOS stops a copy downloaded with the browser. The way
  that needs no setting: `gh run download <run> -n nibtree-native-app -D ~/Downloads/nibtree-native`, then
  `ditto -x -k` on the zip. Not tried yet: part 1 confirms it and writes the exact lines here.
- It runs beside the current app and never touches `~/.nibtree`.
