# nibtree-native The native macOS app

Nibtree Native: the current app's look and behavior in a native macOS app, its screens composed only of `ui/swift`
components, the Rust core of `src-tauri` shared through a bridge, its settings in `~/.nibtree-native` (GitHub issue
#99). Not in this plan: new features, changes to `src/`, and native apps for Windows and Linux.

The work is split into 69 short parts with 8 milestones. Run each part in its own new session so the context stays
small.

## How to start a part

The advisor (the session in `/Users/shibbir/Personal/git-merger`) starts each part in a new session by itself, checks it
from these files and CI, merges it, and starts the next one without stopping, until the plan is done.

To start a part by hand, start a new session in the part's worktree with one line:

```
Continue nibtree-native part N from docs/plans/tasks/nibtree-native/README.md.
```

The session then:

1. Reads this README, its part file, and only the files that part lists under "Read first".
2. Does the steps in order as `ci.md` ("How a part goes") says, and writes its handoff to `results/part-NN.md`.
3. Stops. It does not start the next part, and only the advisor ticks Status. Its last message starts with
   `Part N done: <one fact>` or `Part N blocked: <reason>`.

From split-plan-skill a part session needs only its runner checklist,
`.claude/skills/split-plan-skill/references/running-a-part.md`. This plan runs in delivery mode: every session also
follows `.claude/skills/split-plan-skill/references/delivery-mode.md`, the section for its role; where they differ, this
README wins (a branch and a pull request per part).

## Base

| What | Value | Checked |
|---|---|---|
| Repository | `shibbirweb/nibtree` (public) | 2026-12-25 |
| Facts read at | `feat/GM-146-swift-ui-library`, `1cc0235e`; `develop` was at `895e5694` | 2026-12-25 |
| Starts after | Part 58 of `swift-ui-library`, merged as `2432cfbd`; PR #44 stays open meanwhile | 2026-12-25 |
| Branch | `feat/GM-216-nibtree-native`, from `feat/GM-146-swift-ui-library` at `5318d5cf` | 2026-12-25 |
| Part branches | `feat/GM-216-native-<slug>` from the plan branch, worktree `../native-<slug>` | 2026-12-25 |
| Commits | `<type>:[GM-216] <summary>` (feat, fix, docs, test, chore); no Co-Authored-By | 2026-12-25 |
| Pull request | One draft per part into the plan branch; at a milestone, plan branch into `develop` | 2026-12-25 |
| CI | Every part (`ci.md`) | 2026-12-25 |
| The current app, to compare with | `develop` at `5b65b21e`, merged into this branch after part 5 (D11) | 2026-12-25 |

GM-216 was the first free ticket on 2026-12-25; ask `scripts/version.ts next-ticket` again when the branch is made.

## Rules for every part

- Follow `CLAUDE.md`. Every file at most 120 columns and 300 lines: split it, tests too.
- **Never build, test, lint or run on this laptop** (this overrides "before reporting done" in `CLAUDE.md`): GitHub CI
  does it. One exception (D19): the native app, only through `/Users/shibbir/prefetch/git-merger/local-native`, one at a
  time, and each round of work ends with its `clean`. Allowed too: editing, git, gh, and
  `bun --bun prettier --write <file>` on JSON, TypeScript and Svelte files the part wrote.
- Same look, words, keys and behavior as the current app. When the two must differ, write it in the results file.
- Screens use only `ui/swift` components. No color, size, font or drawing in `native/App`. What is missing becomes a
  library component or prop first, with its story, test and scenario.
- `src/` does not change. In `src-tauri` only additions; desktop, browser, Windows and Linux behave as before.
- Rules and models go into `native/Kit` without SwiftUI or AppKit, so Linux tests them.
- Paths: tabs, tree and history use absolute paths, git commands paths inside the repository, converted in one place.
- Swift 6, warnings are errors. Read your Swift once as the compiler would before each push: names, labels, access,
  `Sendable`, main actor, complete switches. In `#expect`, compare values of one type.
- Try everything on the messy demo, never only on the clean one. Say what was checked, how, and what was not. Never
  write "done" for something nobody tried.
- Never weaken a check to pass it: no lower limit, no removed test, no warning switched off. List it instead.
- Never use the owner's `~/.nibtree`, keychain, real repositories or accounts in a test. Never post global mouse or key
  events. Never `cargo fmt`.
- Commit and push only to the part's branch. Never rewrite history, never force push. The advisor merges.
- A part that turns out too big stops at its clean stop point with `Part N blocked: split`; the advisor adds `Nb`.
- Never commit `.claude/` or the untracked `docs/plans/*.md` notes. No em-dash characters in any file.

## Shared result files

| File | Written by | What it holds |
|---|---|---|
| `results/part-NN.md` | each part | Check list, Done, Left, Decisions, Files, Open questions, By hand, CI runs |
| `features.md` | each part with features | Every feature: its parts, state, and what is missing |
| `library-gaps.md` | parts that close or find a gap | What the library cannot do yet, with ids G01, G02, ... |
| `milestones.md` | parts 4, 13, 24, 34, 48, 57, 64, 69 | What the owner can try, and the run id of the app |
| `measurements.md` | parts 65, 66 | A row per measure: what, native, current app, run, note |
| `sweep.md` | parts 67, 68 | A row per finding: id S01, screen, what differs, state, the check that catches it |
| `bridge.md`, `ci.md` | parts 1 to 3, then on change | The bridge and its reason; how a part goes and the jobs |

A line of a check list: `- [x] <what a person does>: <how it was checked>` or `- [ ] ...: not checked, <why>`.

## Parts

Bold marks a milestone (`milestones.md`). The features of each part are in `features.md`. Parts run one at a time, in
this order.

| Part | File | Model | Output |
|---|---|---|---|
| 1 | `part-01-packages-and-ci.md` | opus | Packages, CI and an empty window |
| 2 | `part-02-rust-bridge.md` | opus | The Rust side of the bridge |
| 3 | `part-03-swift-client.md` | opus | The Swift client and the messy demo |
| 4 | `part-04-first-window.md` | opus | **M1** A window that opens a real repository |
| 5 | `part-05-screen-pictures.md` | opus | Pictures of both apps side by side |
| 6 | `part-06-settings-and-themes.md` | opus | Settings store and color themes |
| 7 | `part-07-windows-and-session.md` | opus | Windows, titles and the session |
| 8 | `part-08-workspace-store.md` | opus | Workspaces in full |
| 9 | `part-09-commands-and-menus.md` | opus | Commands, shortcuts and the menu bar |
| 10 | `part-10-shell-layout.md` | opus | Header, activity bars and panels |
| 11 | `part-11-inputs-and-overlays.md` | opus | Fields, popovers and dialogs in real use |
| 12 | `part-12-notifications-status-bar.md` | opus | Dialogs, toasts, notifications and the status bar |
| 13 | `part-13-welcome.md` | opus | **M2** Welcome screen |
| 14 | `part-14-files-panel.md` | opus | Files panel and file icons |
| 15 | `part-15-file-operations.md` | opus | File operations and drag and drop |
| 16 | `part-16-tabs.md` | opus | Editor tabs |
| 17 | `part-17-file-view.md` | opus | Opening, editing and saving files |
| 18 | `part-18-split-editor.md` | opus | Split editor and sleeping tabs |
| 19 | `part-19-languages-one.md` | opus | Code colors: PHP, YAML, SQL, Go, Java, XML, C and C++ |
| 61 | `part-61-mcp-server.md` | opus | MCP server and command line tool |
| 62 | `part-62-mcp-ui-tools.md` | opus | MCP tools that act on the window |
| 20 | `part-20-languages-two.md` | opus | Code colors: Kotlin, C#, Swift, Ruby, Shell, TOML, Dockerfile |
| 21 | `part-21-code-editing.md` | opus | Editing code |
| 22 | `part-22-code-appearance.md` | opus | How code looks |
| 23 | `part-23-editor-overlays.md` | opus | Folding, sticky scroll, minimap and marks on the scroll bar |
| 24 | `part-24-find-replace.md` | opus | **M3** Find and replace in a file |
| 25 | `part-25-search-everywhere.md` | opus | Search Everywhere: files and actions |
| 26 | `part-26-search-text-symbols.md` | opus | Find in Files, symbols and replace in files |
| 27 | `part-27-navigation.md` | opus | Navigation Bar, Back and Forward |
| 28 | `part-28-changes-list.md` | opus | Changes list |
| 29 | `part-29-commit-box.md` | opus | Commit box |
| 30 | `part-30-remotes.md` | opus | Fetch, pull, push and sign-in prompts |
| 31 | `part-31-diff-view.md` | opus | Diffs |
| 32 | `part-32-diff-staging.md` | opus | Staging from a diff |
| 33 | `part-33-editor-changes.md` | opus | Change marks and the peek in the editor |
| 34 | `part-34-blame.md` | opus | **M4** Blame |
| 35 | `part-35-log.md` | opus | The log and its graph |
| 36 | `part-36-commit-details.md` | opus | Commit details, commit tabs and merge commits |
| 37 | `part-37-branches.md` | opus | Branches and tags |
| 38 | `part-38-branches-popup.md` | opus | Branches popup and comparing branches |
| 39 | `part-39-conflicts.md` | opus | Resolving conflicts |
| 40 | `part-40-merge-tool.md` | opus | The merge tool |
| 41 | `part-41-merge-layouts-mergetool.md` | opus | Merge layouts and git mergetool |
| 42 | `part-42-stashes-shelf.md` | opus | Stashes and shelf |
| 43 | `part-43-git-dialogs.md` | opus | Push, pull, update, merge, rebase, reset and rollback dialogs |
| 44 | `part-44-git-menu-patches-clone.md` | opus | Clone, remotes and patches |
| 45 | `part-45-git-history-tabs.md` | opus | File and line history, reflog, bisect and undo |
| 46 | `part-46-interactive-rebase.md` | opus | Interactive rebase |
| 47 | `part-47-worktrees.md` | opus | Worktrees |
| 48 | `part-48-submodules-lfs.md` | opus | **M5** Submodules and Git LFS |
| 49 | `part-49-terminal.md` | opus | Terminal |
| 50 | `part-50-terminal-features.md` | opus | Terminal features |
| 51 | `part-51-scripts-console.md` | opus | Scripts and Git Console |
| 52 | `part-52-settings-dialog.md` | opus | Settings: the dialog, search, Appearance, Editor and Layout |
| 53 | `part-53-settings-sections.md` | opus | Settings: Git, Terminal, Keyboard Shortcuts, Files and the rest |
| 54 | `part-54-markdown-preview.md` | opus | Markdown: preview and split view |
| 55 | `part-55-markdown-editor.md` | opus | Markdown: the rich editor |
| 56 | `part-56-media.md` | opus | Images, PDF and binary files |
| 57 | `part-57-local-history-compare.md` | opus | **M6** Local History and comparing files |
| 58 | `part-58-ai-agents.md` | opus | AI agents panel |
| 59 | `part-59-ai-tasks-usage.md` | opus | AI tasks, usage and Keep Awake |
| 60 | `part-60-github.md` | opus | GitHub |
| 63 | `part-63-updates-help.md` | opus | Updates, What's New and help |
| 64 | `part-64-memory.md` | opus | **M7** Memory readout and log |
| 65 | `part-65-speed.md` | opus | Speed |
| 66 | `part-66-memory-use.md` | opus | Memory use |
| 67 | `part-67-sweep-files-editor.md` | opus | Sweep: files, editor, search, settings |
| 68 | `part-68-sweep-git-terminal.md` | opus | Sweep: git, merge, terminal, the rest and VoiceOver |
| 69 | `part-69-release.md` | opus | **M8** Packaging, docs and the final check |

## Status

- [x] Plan drafted 2026-12-25.
- [x] Part 1 Packages, CI and an empty window
- [x] Part 2 The Rust side of the bridge
- [x] Part 3 The Swift client and the messy demo
- [x] Part 4 A window that opens a real repository
- [x] Part 5 Pictures of both apps side by side
- [x] Part 6 Settings store and color themes
- [x] Part 7 Windows, titles and the session
- [x] Part 8 Workspaces in full
- [x] Part 9 Commands, shortcuts and the menu bar
- [x] Part 10 Header, activity bars and panels
- [x] Part 11 Fields, popovers and dialogs in real use
- [x] Part 12 Dialogs, toasts, notifications and the status bar
- [x] Part 13 Welcome screen
- [x] Part 14 Files panel and file icons
- [x] Part 15 File operations and drag and drop
- [x] Part 16 Editor tabs
- [x] Part 17 Opening, editing and saving files
- [x] Part 18 Split editor and sleeping tabs
- [x] Part 19 Code colors: PHP, YAML, SQL, Go, Java, XML, C and C++
- [x] Part 61 MCP server and command line tool
- [x] Part 62 MCP tools that act on the window
- [x] Part 20 Code colors: Kotlin, C#, Swift, Ruby, Shell, TOML, Dockerfile
- [x] Part 21 Editing code
- [x] Part 22 How code looks
- [x] Part 23 Folding, sticky scroll, minimap and marks on the scroll bar
- [x] Part 24 Find and replace in a file
- [x] Part 25 Search Everywhere: files and actions
- [ ] Part 26 Find in Files, symbols and replace in files
- [ ] Part 27 Navigation Bar, Back and Forward
- [ ] Part 28 Changes list
- [ ] Part 29 Commit box
- [ ] Part 30 Fetch, pull, push and sign-in prompts
- [ ] Part 31 Diffs
- [ ] Part 32 Staging from a diff
- [ ] Part 33 Change marks and the peek in the editor
- [ ] Part 34 Blame
- [ ] Part 35 The log and its graph
- [ ] Part 36 Commit details, commit tabs and merge commits
- [ ] Part 37 Branches and tags
- [ ] Part 38 Branches popup and comparing branches
- [ ] Part 39 Resolving conflicts
- [ ] Part 40 The merge tool
- [ ] Part 41 Merge layouts and git mergetool
- [ ] Part 42 Stashes and shelf
- [ ] Part 43 Push, pull, update, merge, rebase, reset and rollback dialogs
- [ ] Part 44 Clone, remotes and patches
- [ ] Part 45 File and line history, reflog, bisect and undo
- [ ] Part 46 Interactive rebase
- [ ] Part 47 Worktrees
- [ ] Part 48 Submodules and Git LFS
- [ ] Part 49 Terminal
- [ ] Part 50 Terminal features
- [ ] Part 51 Scripts and Git Console
- [ ] Part 52 Settings: the dialog, search, Appearance, Editor and Layout
- [ ] Part 53 Settings: Git, Terminal, Keyboard Shortcuts, Files and the rest
- [ ] Part 54 Markdown: preview and split view
- [ ] Part 55 Markdown: the rich editor
- [ ] Part 56 Images, PDF and binary files
- [ ] Part 57 Local History and comparing files
- [ ] Part 58 AI agents panel
- [ ] Part 59 AI tasks, usage and Keep Awake
- [ ] Part 60 GitHub
- [ ] Part 63 Updates, What's New and help
- [ ] Part 64 Memory readout and log
- [ ] Part 65 Speed
- [ ] Part 66 Memory use
- [ ] Part 67 Sweep: files, editor, search, settings
- [ ] Part 68 Sweep: git, merge, terminal, the rest and VoiceOver
- [ ] Part 69 Packaging, docs and the final check

## Decisions

The owner's: D3, D7, D9, D10, D17 to D20. The planner's, assumed until the owner answers: the rest.

- D1 (2026-12-25): the bridge is a small C interface over the `host` layer (`bridge.md`, choice A). Reason: all 228
  commands at once, proven by the browser version, the smallest change to shared code.
- D2 (2026-12-25): code lives in `native/Kit` and `native/App`. Reason: the kit compiles and tests on Linux.
- D3 (2026-12-25): one part at a time, each merged when its checks pass, without stopping. Reason: the owner's rule.
- D4 (2026-12-25): every part runs on `claude-opus-5-6`, called `opus` above. Reason: the owner's choice for the
  library.
- D5 (2026-12-25): one ticket for the plan and no GitHub issue per part. Reason: as the library plan did.
- D6 (2026-12-25): a part opens its PR as a draft; macOS jobs start when it is ready. Reason: scarce macOS runners, and
  still no part merges uncompiled, which cost the library a day.
- D7 (2026-12-25): no build, test, lint or run on the laptop. Reason: the owner's rule.
- D8 (2026-12-25): the match of whole screens is a report with reasons, not a gate. Reason: components have their gate,
  and a gate on clean screens hid the first try's bugs.
- D9 (2026-12-25): timing against the web stays paused; parts 65 and 66 measure the app. Reason: the owner's decision.
- D10 (2026-12-25): every part is tried on the messy demo. Reason: the owner's rule after the first try.
- D11 (2026-12-25): the current app is compared as it is at one `develop` commit, moved only at a milestone, with what
  changed added to the next parts. Reason: a moving target cannot be matched.
- D12 (2026-12-25): no `CHANGELOG.md` lines until the owner releases the app, as they feed the current app's What's New.
  Developer chapters are written at milestones, from the results files. Reason: nobody can install it before.
- D13 (2026-12-25): Mermaid is drawn by a hidden web view, made only for a page with a diagram and let go when idle; it
  returns a picture. Reason: Mermaid is JavaScript, and a port would be a project of its own.
- D14 (2026-12-25): the native app keeps its own GitHub sign-in under its own keychain name. Reason: it must not disturb
  the current app, and unsigned builds make macOS ask again.
- D15 (2026-12-25): its command line tool is `nibtree-native`. Reason: both apps can be installed together.
- D16 (2026-12-25): the advisor writes a part's Code section just before it starts, short: new names, files and the
  pattern to copy, from the results before it. Reason: written now, it would be out of date.
- D17 (2026-12-25): the plan branch starts from the common Swift branch, and parts commit, push and merge into it
  without asking. Reason: the owner's yes to Q1 and Q2. Merging into `develop` still needs the owner's word each time.
- D18 (2026-12-25): Linux and Windows checks gate a merge; no part waits for a macOS runner. The advisor reads the
  macOS run when it arrives, and the next part fixes a failure first. Replaces the second half of D6. Reason: the
  owner's "do not stop, CI will run when it gets a runner".
- D19 (2026-12-27): the native app may be built and run on the laptop during development, through `local-native` only,
  and cargo and Swift caches are cleared after each round. Test suites and lint stay on GitHub. Changes D7. Reason: the
  owner's word; macOS runners take hours.
- D20 (2026-12-27): parts 61 and 62 run right after part 19, without their settings screens, which part 63 brings.
  Reason: the owner wants the app tested locally through its MCP server, all tools on; so from then on each part is
  tried through it, in a home of its own with the demos, never the owner's repositories or settings.
- D21 (2026-12-27): a part that changes the screen merges only after the advisor looked at its native pictures, from
  the laptop or a macOS run. Changes D18 for those parts. Reason: part 18 merged unseen and left the editor blank.

## Handoff

- Done: the plan (this folder) and its branch. Part 1 is merged.
- Left: parts 2 to 69 in order; the owner's answers to Q4 to Q10 before the parts they name.
- Decisions: D1 to D21.
- Files: this folder.
- Open questions: for the owner, each with the planner's recommendation. Q1 and Q2 are answered in D17. Q3,
  the bridge, was not answered on its own: it goes on as recommended (D1), an assumption until the owner says otherwise.
  - Q4 At each milestone, merge the plan branch into `develop` when everything passes? Recommended: yes, with your
    word each time. It keeps the branches close, and no release carries the native app until you turn it on. Parts go
    on while you decide.
  - Q5 Before part 7: start with empty settings, or copy those of `~/.nibtree` once? Recommended: empty. The files have
    the same form, so you can copy them by hand.
  - Q6 Before part 54: Mermaid as in D13? Recommended: yes. The other way is to show a diagram's source.
  - Q7 Before part 60: a sign-in of its own, D14? Recommended: yes, until the app is signed.
  - Q8 Before part 69: signing and notarizing need an Apple developer account (issue #71). Recommended: get it before
    the first public beta; testers can open unsigned builds until then.
  - Q9 Before part 69: its name and release line. Recommended: "Nibtree Native", as a beta beside the current app.
  - Q10 The likely web bugs in `library-gaps.md`: fix them in the current app? Recommended: yes, as separate PRs into
    `develop` that change both twins, not in this plan.
