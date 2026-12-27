# Part 59: AI tasks, usage and Keep Awake

## Goal

New Task with its worktree, the usage readout, and keeping the computer awake.

Features finished here: `ai-tasks`, `ai-usage`, `keep-awake`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-58.md`.
- What it must do, in `docs/wiki/`: `usage/AI-Tasks.md`, `developer/How-AI-Tasks-Work.md`, `usage/AI-Usage.md`,
  `developer/How-AI-Usage-Works.md`, `usage/Keep-Computer-Awake.md`, `developer/How-Keep-Awake-Works.md`.
- `src/lib/ai/NewTaskDialog.svelte`, `aiTasks.ts`, `taskModel.ts`, `AiUsage.svelte`, `usageView.ts`,
  `KeepAwake.svelte`, `keepAwakeModel.ts`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- `ai_usage` reads local sign-ins of other programs; a test must use made-up files only, and no key may reach a log or
  a picture.
- Commands it uses: `ai_usage`, `set_keep_awake`, `prepare_worktree`.
- Components it is made of: `NDialog`, `NMeter`, `NChoiceMenu`, `NPopover`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the three models.
3. Build the dialog, the usage popover and the menu.
4. Add the scene `ai-usage` with made-up numbers.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add `aiUsage` to the MCP tool `get_app_state`.

## Done when

- Tests: `AiTasksTests`, `TaskModelTests`, `UsageViewTests`, `KeepAwakeModelTests` from the web tests; closing the
  window ends Keep Awake.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No sign-in, an old one, no
  network; Two windows that both keep awake.
- Every job named under Known facts passes on the PR's last commit.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Start a task and see its worktree.
- Do not tick README Status: the advisor does after the merge.
