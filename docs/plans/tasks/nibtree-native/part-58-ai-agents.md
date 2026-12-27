# Part 58: AI agents panel

## Goal

The panel of agent sessions: start, resume, state, permission questions and the agent settings.

Features finished here: `ai-agents`.

## Read first

- `README.md`, `ci.md` ("How a part goes", the jobs), `results/part-57.md`.
- `library-gaps.md`: G20.
- What it must do, in `docs/wiki/`: `usage/AI-Agents.md`, `developer/How-the-AI-Panel-Works.md`.
- `src/lib/ai/` without tasks, usage and keep awake.
- `src/lib/views/settings/AiSettings.svelte`.

## Known facts

All read 2026-12-25 at `1cc0235e` unless a line says otherwise.

- Commands it uses: `find_agent_programs`.
- Components it is made of: `NSessionTabs`, `NTree`, `NTerminalView`, `NSettingRow`.
- CI (`ci.md`): C, K, F and W on every push of the draft; then A and L (the library changes) on macOS once ready.

## Code

To be written just before this part starts.

## Steps

1. Set up the branch and write the check list for this part in its results file first (`ci.md`, "How a part goes").
2. Port the agents, their states from terminal output, projects and sessions.
3. Close G20 and build the panel and its settings.
4. Add the scene `ai-panel`.
5. Finish as `ci.md` says: draft PR, Linux jobs, read the Swift code as the compiler would, ready, macOS jobs, results
   file, `features.md`.
6. Add `ai` to the panels of the MCP tool `show_panel`. Add `aiPanelOpen` to the MCP tool `get_app_state`.

## Done when

- Tests: `AgentsTests`, `AgentConfigTests`, `AgentStatusTests`, `PanelViewTests`, `ProjectsTests`, `SessionsTests`
  from the web tests.
- Edge cases tried on the messy demo, each marked checked or not in the results file: No agent installed; An agent
  that ends with an error; 20 sessions with long names.
- Every job named under Known facts passes on the PR's last commit.
- G20: closed in `library-gaps.md`, or its rest listed there.
- `features.md` says what is done and what is missing, with nothing called done that was not tried.

## Review before ending

- Look at the pictures of each new scene beside the current app's, light and dark, clean and messy.
- Compare three labels and three keys with the current app's source.
- Try by hand (in the results file, for the owner): Run a session and answer a permission question.
- Do not tick README Status: the advisor does after the merge.
