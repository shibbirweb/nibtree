# Installing split-plan-skill

These instructions are written so that any AI coding agent (Claude Code, Codex, Cursor, GitHub Copilot, Gemini CLI, OpenCode, Aider, or similar) can carry them out when a person says "install this skill" and pastes this repository's link. A person can follow them too.

The skill is the repository itself, in the open Agent Skills format: `SKILL.md` at the root with `name` and `description` frontmatter, and `assets/`, `references/`, `scripts/` and `examples/` beside it. Installing means placing a copy of this folder, named `split-plan-skill`, in a folder your agent loads skills from.

There are two ways to place it, both in step 3: the npx installer `@shibbirweb/split-plan-skill` (the first choice when Node 18 or newer is available) and a manual copy (the fallback). Every other step is the same for both.

## 0. Work out your environment

Before anything else, work out which agent you are and which folders you load skills from. Use the table in step 2. If your agent is not in it, or you are not sure, read your own documentation or ask the person. Do not guess: a skill placed in a folder your agent never reads installs without errors and never loads.

Also check whether the person uses more than one agent in this project (for example `.claude/`, `.cursor/`, `.gemini/` or `.github/copilot-instructions.md` at the repo root). Step 2 covers that case.

While you are at it, note whether you can start a new session with a brief and are told when that session ends a turn. That decides which mode the skill runs in (step 6); you do not need to change anything for it now.

## 1. Ask where it goes

Before copying anything, ask the person one question and wait for the answer:

> Install split-plan-skill for this project only (committed with the repo, so teammates get it too), or for your user account (available in every project on this machine)?

Name the real folders for your agent from the table in step 2 when you ask. Skip the question only when the request already names the scope ("install it globally", "add it to this repo"), or when your agent has a single scope (the Claude desktop app and claude.ai). If you cannot ask, for example in a non-interactive run, use the project scope inside a repository and the user scope otherwise, and say which one you chose in your report.

## 2. Pick the folder

The folder depends on the agent. Use the first folder listed for yours.

| Agent | Project scope | User scope |
|---|---|---|
| Claude Code | `.claude/skills/split-plan-skill/` | `~/.claude/skills/split-plan-skill/` |
| Codex | `.agents/skills/split-plan-skill/` | `~/.agents/skills/split-plan-skill/` |
| Gemini CLI | `.agents/skills/split-plan-skill/` (or `.gemini/skills/`) | `~/.agents/skills/split-plan-skill/` (or `~/.gemini/skills/`) |
| Cursor | `.agents/skills/split-plan-skill/` (or `.cursor/skills/`) | `~/.agents/skills/split-plan-skill/` (or `~/.cursor/skills/`) |
| GitHub Copilot | `.agents/skills/split-plan-skill/` (or `.github/skills/`) | `~/.agents/skills/split-plan-skill/` (or `~/.copilot/skills/`) |
| OpenCode | `.agents/skills/split-plan-skill/` (or `.opencode/skills/`) | `~/.agents/skills/split-plan-skill/` (or `~/.config/opencode/skills/`) |
| Claude desktop app or claude.ai | not applicable | upload the `.skill` file from the latest GitHub release under Settings, Capabilities, Skills |
| Another agent that supports Agent Skills | its documented project skills folder; many read `.agents/skills/` | its documented user skills folder; many read `~/.agents/skills/` |
| An agent with no skills support | clone anywhere, for example `tools/split-plan-skill/`, then add the rule from step 5 to its instructions file (`AGENTS.md`, `.cursor/rules`, `.github/copilot-instructions.md`, `GEMINI.md`, or equivalent) | same, in the user-level instructions file |

`.agents/skills/` is the shared folder most agents read. Claude Code reads only `.claude/skills/`.

**More than one agent in the project.** When the agents include Claude Code and one that does not read `.claude/skills/` (Codex or Gemini CLI), install once in `.agents/skills/split-plan-skill/` and link the Claude Code folder to it, so there is one copy to update:

```bash
mkdir -p .claude/skills
ln -s ../../.agents/skills/split-plan-skill .claude/skills/split-plan-skill
```

The same two commands work for the user scope from your home folder (`~/.claude/skills/split-plan-skill` linked to `~/.agents/skills/split-plan-skill`). Agents that read both folders (Cursor, GitHub Copilot, OpenCode) may then list the skill twice. That is harmless; tell the person if you see it. When every agent in the project reads `.claude/skills/`, a single copy there is enough.

The installed folder must be named `split-plan-skill` (the `name` in the frontmatter). Do not nest it as `split-plan-skill/split-plan-skill/`.

## 3. Install the files

### 3a. With the npx installer (first choice)

Use this route when `node --version` prints v18 or newer, you can run shell commands with network access, and every agent from step 0 is one of the installer's: `claude-code`, `codex`, `cursor`, `github-copilot`, `gemini-cli`, `opencode`. Pass the agents and the scope you worked out in steps 0 and 1:

```bash
npx --yes @shibbirweb/split-plan-skill --agents <agent> --scope <scope> --yes
```

- `<agent>` is one id, or several separated by commas when the person uses more than one agent in the project (for example `claude-code,codex`). The installer applies the step 2 rule itself: one copy in `.agents/skills/split-plan-skill/`, and a link from `.claude/skills/split-plan-skill` when Claude Code is picked with another agent.
- `<scope>` is `project` or `user`. For `project`, run it from the repository root, or add `--dir <project folder>`.
- The first `--yes` is npx's own, so it does not stop to ask about downloading the package; the last one tells the installer to ask nothing. Without a terminal the installer needs both `--agents` and `--scope` and never guesses them.
- Add `--dry-run` first if you want to show the person the folders before anything is written.

The installer prints each folder it wrote. If it reports that `split-plan-skill` is already there with this version, nothing changed and you can go to step 4. If it stops because an existing `split-plan-skill` folder differs, nothing was written: ask the person whether to replace it, and only on a yes run the same command with `--force`.

If it reports the old `split-plan` install (version 0.1.0 used that name), the agent would load the skill twice. Ask the person whether to remove it; on a yes run the same command with `--force`, which also removes the old folder or link and prints what it removed.

If npx is missing, fails to download the package, or your agent is not in the list above, use 3b.

### 3b. By copying the folder (fallback)

If `<target>/split-plan-skill` already exists, stop and ask whether to replace it; do not merge two versions.

Replace `<target>` below with the skills folder from step 2, for example `.agents/skills` or `.claude/skills`, and create it first:

```bash
mkdir -p <target>
```

With git available:

```bash
git clone --depth 1 https://github.com/shibbirweb/split-plan-skill <target>/split-plan-skill
rm -rf <target>/split-plan-skill/.git
```

Without git:

```bash
curl -L https://github.com/shibbirweb/split-plan-skill/archive/refs/heads/main.zip -o split-plan-skill.zip
unzip -q split-plan-skill.zip
mv split-plan-skill-main <target>/split-plan-skill
rm split-plan-skill.zip
```

If the person wants to keep the skill updatable, keep the `.git` folder and skip the `rm -rf` line. When the person uses Claude Code together with Codex or Gemini CLI, add the link from step 2 after copying.

## 4. Verify

Run these from the repository root (or wherever `<target>` lives) and report the results. They work the same after 3a and 3b; `<target>` is the folder that holds the real copy (`.agents/skills` when the installer linked Claude Code to it):

```bash
test -f <target>/split-plan-skill/SKILL.md && head -2 <target>/split-plan-skill/SKILL.md
node <target>/split-plan-skill/scripts/validate_plan.js <target>/split-plan-skill/examples/sample-plan
```

Expected: the first command prints `---` and `name: split-plan-skill`; the validator prints a line starting with `OK`. Node 18 or newer is required for the validator; the plans the skill writes are plain Markdown and need nothing installed.

If you cannot run shell commands, give the person these commands and ask them to run them and share the output.

Most agents load skills when a session starts. After installing, tell the person to start a new session and confirm `split-plan-skill` appears in the agent's skills list (for example `/skills` in Claude Code). Do not try to hot-load it.

## 5. Hook it up where there is no skills support

Add this rule to the agent's instructions file, with the real path:

```
When asked to plan a task too big for one session, to split work into parts that each run in a new session, to continue or resume part N of a plan, or to run all the parts of a plan, read tools/split-plan-skill/SKILL.md, then the one reference file it names for the request, and follow them exactly; the templates are in tools/split-plan-skill/assets/ and the validator is tools/split-plan-skill/scripts/validate_plan.js.
```

## 6. Tell the person how to use it

Once installed, plain requests trigger it:

- "plan this migration so each part runs in a new session"
- "split this audit into parts, the context keeps blowing up"
- "continue multi-currency part 3 from docs/plan/multi-currency/README.md"
- "run all the parts until the plan is done"

The skill first verifies the facts, then writes a plan folder (a README plus one short part file per session) and checks it with the validator. How the parts run depends on the agent:

- **Advisor mode.** When the agent can start a new session with a brief and is told when it ends a turn, the session the person talks to starts each part in its own new session, checks the result from the plan files and moves on until the plan is done. It pauses and asks only for approvals, commits or pushes, blocked parts, open questions or a part that fails its check twice. The person sees one line of progress per part.
- **Start then "next".** When the agent can start sessions but is not told when they end, it starts each part and asks the person to say "next" when it has finished.
- **Manual mode.** When the agent cannot start sessions, it gives a one-line start message per part, for example `Continue multi-currency part 1 from docs/plan/multi-currency/README.md.`, and the person pastes it into a new session.

For code, a plan can also run in **delivery mode** (`references/delivery-mode.md`) with either way above: every part commits to one branch, each part has a Model (a cheaper model for mechanical parts), the advisor writes each part's Code section just before it starts, and finished plans are archived. Only when the person wants it kept in sync with their code host (for example GitHub), it also opens a draft pull request, runs CI once at the last part by default (or on every part, if the person chooses), and each part can be a tracker issue.

Tell the person which mode their agent supports.

## Updating

Installed with npx: run the step 3a command again with `@shibbirweb/split-plan-skill@latest` and `--force`, so npx does not reuse an older cached version; it replaces the old copy with the newest one. With the `.git` folder kept: `git -C <target>/split-plan-skill pull`. Otherwise repeat step 3b after removing the old folder.

From 0.1.0, which was named `split-plan`: install 1.0.0 or newer with step 3, then delete `<target>/split-plan` and the `.claude/skills/split-plan` link if there is one. The npx installer reports both, and removes them when run with `--force`.

## Uninstalling

Delete `<target>/split-plan-skill`, any link made to it in step 2 or by the installer (`.claude/skills/split-plan-skill`), and any rule added in step 5. Plan folders the skill wrote in a project (for example `docs/plan/<task-id>/`) belong to that project; leave them unless the person asks.
