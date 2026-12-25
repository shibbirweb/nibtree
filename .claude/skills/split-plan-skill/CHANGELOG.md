# Changelog

Every user-visible change to split-plan-skill and its installer is recorded here.

Format, checked by `.github/scripts/changelog-section.js --check`:

- One `## [X.Y.Z] - YYYY-MM-DD` section per released version, newest first. The version matches `package.json` `version`.
- Inside a section, `### Features` and `### Fixes` with one `- ` line per change. Leave out a subsection that would be empty.
- Changes merged before their version is chosen go under `## [Unreleased]` at the top. To release, rename it to the new version and date, and set the same version in `package.json`.

The release workflow uses the body of the version's section, without its `##` heading, as the GitHub release description.

## [1.1.0] - 2026-12-06

### Features

- Delivery mode (`references/delivery-mode.md`), for code committed to one branch per plan, with a Model column: a cheaper model for mechanical parts, the strongest for subtle ones and the advisor. The person approves the branch once, at plan time; merging still asks.
- Delivery mode, only when the person wants the plan kept in sync with a code host such as GitHub: one draft pull request per plan that the last part marks ready, CI as often as the person chooses (by default once, at the last part, since CI minutes can cost money on private repositories; or on every part, which then fixes what it broke in its own session), and an optional Issue column makes each part a tracker issue that the advisor closes once it has checked the part.
- Delivery mode: a `## Code` section in every part file (files, new names, pseudocode, the pattern to copy with `path:line`), written by the advisor just before the part starts, so the runner decides nothing about naming or structure. Finished plans are archived instead of deleted.
- `assets/delivery-readme-additions.md` and `assets/delivery-part-additions.md`: the blocks delivery mode adds to the two templates, kept apart so plans without the mode pay nothing for it.
- `scripts/validate_plan.js`: for a README that names `references/delivery-mode.md`, also checks the Branch row in Base, a filled Model column (and Issue column, if there is one), a Code section between Known facts and Steps in every part file, and that the next unticked part's Code is no longer the placeholder.

## [1.0.1] - 2026-12-04

### Features

- `README.md`: a "How it saves context" section with Mermaid diagrams of one long session against split sessions, what each session loads (with the measured token counts), and the advisor loop, each followed by a one-line text summary for readers where Mermaid does not render.

## [1.0.0] - 2026-12-04

### Features

- First release as `split-plan-skill`: the skill name in `SKILL.md`, the installed folder (`.agents/skills/split-plan-skill/`, `.claude/skills/split-plan-skill/`), the CLI command and the npm package `@shibbirweb/split-plan-skill` all use it, so the name says it is a skill. Run it with `npx @shibbirweb/split-plan-skill`.
- Version 0.1.0 was published as `@shibbirweb/split-plan` and has been unpublished from npm. To move an install of 0.1.0, run the new installer, then remove the old `split-plan` folder and the `.claude/skills/split-plan` link if there is one. The installer reports an old `split-plan` install in the skills folders it writes to, and removes it when run with `--force`, so an agent does not load the skill twice.

## [0.1.0] - 2026-12-04

### Features

- `SKILL.md`: plan a task too big for one short session as a plan folder, a README with the rules, shared result formats, a parts table, a status checklist and a handoff, plus one short part file per session.
- Facts are gathered and verified against the live source before they go into the plan, so no later session builds on a stale fact.
- Running a part: read the README, the part file and only the files it lists, do the steps in order, write results to files, tick Status, rewrite Handoff and stop.
- Changing a plan under way: finished parts keep their numbers, new parts are inserted as `03b`, and every change is recorded in Decisions.
- Advisor mode: when the agent can start new sessions and is told when they end, the session the person talks to starts every part, checks each result from the files and moves on until the plan is done, pausing only for approvals, blocked parts or open questions. Manual mode gives a one-line start message per part instead.
- Small context cost: the description is under 400 characters, and `SKILL.md` is a short router that sends each role to one reference file (`planning.md`, `running-a-part.md`, `advisor.md`, `changing-a-plan.md`), so a part session reads only the runner checklist.
- A "Fit this skill to your environment" table with a fallback for every capability, so the skill works in any agent that reads Agent Skills.
- Templates for the plan README and the part file, and references on sizing a part, running a part and the advisor loop.
- `scripts/validate_plan.js`: checks a plan folder against the templates (required headings, Parts table, part files and Status agree, filled Steps and Done when, Handoff fields, the start line, no Decision id used twice, no em-dash characters). Node 18 or newer, no dependencies.
- `examples/sample-plan/`: a made-up 5-part plan with part 1 finished, shipped with the skill so every install can be verified with the validator.
- npx installer `@shibbirweb/split-plan`: pick one or more agents (Claude Code, Codex, Cursor, GitHub Copilot, Gemini CLI, OpenCode) and project or user scope, or pass `--agents`, `--scope` and `--yes`. `--dry-run` and `--force` are supported, and nothing is written until every target passes its check.
