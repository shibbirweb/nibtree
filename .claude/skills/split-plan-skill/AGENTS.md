# AGENTS.md

This repository is an Agent Skill called `split-plan-skill`, in the open Agent Skills format that Claude Code, Codex, Cursor, GitHub Copilot, Gemini CLI, OpenCode and many other agents load. It plans a task too big for one short session as a plan folder: a README with the rules, the shared result formats, a parts table, a status checklist and a handoff, plus one short part file per session. Each part runs in its own fresh session, so every session starts small.

The skill works in two modes:

- **Advisor mode** (`references/advisor.md`): when the agent can start new sessions and is told when they end, the session the person talks to starts every part in a new session itself, checks each result from the files and moves on until the plan is done, pausing only for approvals, blocked parts or open questions.
- **Manual mode**: when it cannot, the agent gives a one-line start message per part, and the person pastes it into a new session.

Either can run a plan in **delivery mode** (`references/delivery-mode.md`), for code committed to one branch: a Model column, a Code section per part written just before it starts, and archived plans. Its sync with a hosted remote (a draft pull request, CI per part, an Issue column) applies only when the person wants the plan kept in sync; the mode must read correctly without it. A README that names that file is a delivery plan.

What to do here:

- Asked to **install this skill** into a project or a machine: follow `INSTALL.md` step by step. It starts by working out which agent you are and asking whether to install for this project or for every project, then runs the npx installer (`npx --yes @shibbirweb/split-plan-skill --agents <agent> --scope <scope> --yes`) when Node 18 or newer is available, or copies the folder otherwise. Report the verification output.
- Asked to **use** the skill (plan a big task, split work into parts, continue part N of a plan, run all the parts): read `SKILL.md`, then only the one reference file its routing table names for your role, and follow it. Its "Fit this skill to your environment" table says what to do when you lack a capability such as starting a new session, writing files or running commands.
- Asked to **change** this repository: follow the rules below.

Nothing in this repository needs to be built or installed to work; the validator, the installer and the tests run on Node 18 or newer with no dependencies.

## What this is

The repo root is the skill itself: `SKILL.md` at the top, with `assets/`, `references/`, `scripts/`, `examples/` and `evals/` beside it, so cloning it into an agent's skills folder (for example `.agents/skills/` or `.claude/skills/`) installs it. Everything here is published under the MIT license and read by people outside any one company, using many different agents.

- `assets/readme-template.md` and `assets/part-template.md`: the plan README and part file every plan starts from.
- `SKILL.md`: a short router. Why the skill exists, the three roles, a table that sends each request to one reference file, the capability table, the validator command and the rules every role shares.
- `references/planning.md`: the planner (where the plan goes, gathering facts, cutting parts, writing the README and part files, result formats, validating, handing over).
- `references/sizing.md`: how to tell a part is too big, with a worked example, linked from `planning.md`.
- `references/running-a-part.md`: the checklist a part session follows, with end report and Handoff examples. A runner needs no other skill file.
- `references/advisor.md`: the advisor loop as a checklist, a sample brief, sample progress lines and the pause list.
- `references/changing-a-plan.md`: inserting (`3b`), dropping and recording changes to a plan under way.
- `references/delivery-mode.md` with `assets/delivery-readme-additions.md` and `assets/delivery-part-additions.md`: delivery mode for every role. Its detail stays in these three files, so a plan that does not use it pays only for its row in `SKILL.md`; `tests/budget.test.js` checks that the base templates and references never mention it.
- `scripts/validate_plan.js`: checks a plan folder against the templates.
- `examples/sample-plan/`: a made-up 5-part plan with part 1 finished, which must always pass the validator.
- `bin/split-plan-skill.js` and `package.json`: the npx installer, published to npm as `@shibbirweb/split-plan-skill` and run with `npx @shibbirweb/split-plan-skill`. It shows a checkbox list of agents and a project or user choice, or takes `--agents`, `--scope` and `--yes`, and copies the skill files (`SKILL_FILES` in the script, the same list as `files` in `package.json` minus `bin/`) into the folders `INSTALL.md` step 2 names.
- `tests/run-tests.js`, `tests/installer.test.js`, `tests/changelog.test.js` and `tests/budget.test.js`: validator, installer, changelog script and context budget tests; `evals/evals.json`: example prompts for testing the skill. These stay in the repository and are not installed.
- `CHANGELOG.md`: one section per version with Features and Fixes; `.github/scripts/changelog-section.js` prints a version's section (the GitHub release description) and checks the format. Neither is installed or published to npm.

## Rules

- Keep the skill generic. No company names, product names, internal hostnames, ticket ids, people, repository names, database names, customer data, or code quoted from private repositories anywhere in this repo. Examples use made-up projects (the sample plan's bookstore).
- Keep the skill agent agnostic. `SKILL.md` and the references name capabilities (start a new session, be told when it ends, write files, run a command, ask a question, read the live source), never one agent's tool names, and every capability has a fallback in its "Fit this skill to your environment" table. A specific agent or tool may appear only as an example.
- Keep both modes working, with and without delivery mode. A change to how parts are started, checked or reported must still read correctly for advisor mode and for manual mode, and the end report line (`Part <id> done: <one fact>` / `Part <id> blocked: <reason>`) must keep the same shape in `SKILL.md`, `references/planning.md`, `references/running-a-part.md`, `references/advisor.md`, the templates and the sample plan.
- Never use the em-dash character in any file. Use a comma, colon or period.
- The templates in `assets/` and the sample plan in `examples/sample-plan/` must keep the headings the validator requires. When you add or rename a required heading, change the templates, the sample plan, `scripts/validate_plan.js` and its tests in the same change.
- `scripts/validate_plan.js` must keep printing `OK` on `examples/sample-plan` and failing on every broken copy in `tests/run-tests.js`. Add a check there, with a test, whenever a real plan shipped with a defect the script could have caught.
- Keep the context budget, checked by `tests/budget.test.js`: `description` at most 400 characters, `SKILL.md` at most 100 lines, each `references/*.md` at most 200 lines, and every reference reachable from `SKILL.md`. Why: hosts load the description into every session of every agent, `SKILL.md` into every session that uses the skill (every part session included), and a reference only when a role opens it. So the description says only what the skill does and when to use it, `SKILL.md` only routes and holds what every role shares, and each role's detail lives in its own reference, so a runner reads `running-a-part.md` and nothing else. Put new detail in the role's reference, not in `SKILL.md`, and say each rule in one place.
- Keep the frontmatter valid for the Agent Skills specification (`name` matching the folder name). Explain the why behind each instruction rather than adding capitalized MUSTs.
- JavaScript: semicolons, trailing commas in multi-line literals, `if` blocks always with braces, Node 18 or newer, no external dependencies.
- `INSTALL.md` is written for an AI agent to execute from a pasted link. When the layout, folder name, verification commands, the modes or the skills folders an agent reads change, update it, `README.md` and `llms.txt` in the same change.
- `bin/split-plan-skill.js` uses Node built-ins only and must keep running on Node 18. Its agent table (ids, which agents read `.agents/skills/` and `.claude/skills/`) must match `INSTALL.md` step 2: change both, the `README.md` Install section and `tests/installer.test.js` in the same change. Write only inside the folders the person picked, and never write anything before every target has passed its check.
- A file or folder added to the installed skill goes into `SKILL_FILES` in `bin/split-plan-skill.js` and `files` in `package.json` together; the installer tests check that the two lists agree.
- Every user-visible change (skill instructions, templates, validator, installer) adds a `- ` line under `### Features` or `### Fixes` in `CHANGELOG.md`, in `## [Unreleased]` until a version is chosen. Tests, CI and wording fixes in this file need none.
- `CLAUDE.md` only imports this file, so Claude Code reads the same rules. Put rules here, not there.

## Commands

```bash
node tests/run-tests.js                                  # validator on the sample plan and on broken copies
node tests/installer.test.js                             # npx installer (bin/split-plan-skill.js) in temp folders
node tests/changelog.test.js                             # changelog script on sample changelogs, and CHANGELOG.md
node tests/budget.test.js                                # description, SKILL.md and reference sizes, prints them
node .github/scripts/changelog-section.js --check        # CHANGELOG.md format and a section for the package.json version
node .github/scripts/changelog-section.js 0.1.0          # prints that version's section
node scripts/validate_plan.js examples/sample-plan       # must print OK
node scripts/validate_plan.js <plan folder>              # checks any plan folder
```

## Releasing

A merge into `main` with a new `package.json` version is the release. Never tag by hand and never run `npm publish` by hand.

1. In the pull request, set the new version in `package.json` `version` (semantic versioning) and rename `## [Unreleased]` in `CHANGELOG.md` to `## [X.Y.Z] - YYYY-MM-DD` with the same version (or add that section), with its `### Features` and `### Fixes` lines. CI fails the pull request when the version has no section or the section is empty.
2. Merge the pull request into `main`.
3. `.github/workflows/release.yml` runs on the push to `main`. When tag `vX.Y.Z` already exists it stops with a notice: nothing to release, so a merge that keeps the version releases nothing. Otherwise it runs the tests, the validator, the em-dash check and the changelog check, publishes `@shibbirweb/split-plan-skill` to npm with provenance using the `NPM_TOKEN` repository secret, then creates tag `vX.Y.Z` and the GitHub release titled `vX.Y.Z` with that version's changelog section as its description.

npm sign-in: the first publish uses the `NPM_TOKEN` repository secret. After it, add a trusted publisher for the package on npmjs.com (GitHub Actions, repository `shibbirweb/split-plan-skill`, workflow file `release.yml`). The job updates npm to 11.5.1 or newer and keeps `id-token: write`, so npm then publishes through OIDC, and the `NPM_TOKEN` secret can be removed. The workflow file name must stay exactly what was entered on npmjs.com: renaming `release.yml` breaks publishing until the trusted publisher is updated.

When a release run fails part way, fix the cause and run the workflow again from the Actions tab (`workflow_dispatch` on `main`): it skips npm publish when that version is already on npm and creates the missing tag and release. A `.skill` file (a zip of the installed files) can be attached to the GitHub release by hand for people who install through the Claude desktop app or claude.ai.
