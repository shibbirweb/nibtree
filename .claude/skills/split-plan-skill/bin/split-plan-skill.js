#!/usr/bin/env node
// Installs split-plan-skill into the skills folders of the agents a person picks.
// Usage: npx @shibbirweb/split-plan-skill [--agents <list>] [--scope project|user] [--dir <folder>]
//        [--yes] [--dry-run] [--force] [--help] [--version]
// Node built-ins only, Node 18 or newer. The folder rules follow INSTALL.md step 2.
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const readline = require('readline');

const SKILL_NAME = 'split-plan-skill';
// The name version 0.1.0 installed under. A copy left there makes an agent load the skill twice.
const OLD_SKILL_NAME = 'split-plan';
const PACKAGE_ROOT = path.join(__dirname, '..');
const VERSION = require(path.join(PACKAGE_ROOT, 'package.json')).version;

// The skill files, as in package.json "files" minus bin/.
const SKILL_FILES = ['SKILL.md', 'assets', 'references', 'scripts', 'examples', 'LICENSE', 'README.md'];
const IGNORED_NAMES = new Set(['.DS_Store']);

const CLAUDE_FOLDER = path.join('.claude', 'skills');
const SHARED_FOLDER = path.join('.agents', 'skills');

// sharedReader: reads .agents/skills/. alsoReadsClaude: reads .claude/skills/ too, so a link
// from there may make it list the skill twice (INSTALL.md step 2).
const AGENTS = [
  {id: 'claude-code', label: 'Claude Code', sharedReader: false, alsoReadsClaude: true},
  {id: 'codex', label: 'Codex', sharedReader: true, alsoReadsClaude: false},
  {id: 'cursor', label: 'Cursor', sharedReader: true, alsoReadsClaude: true},
  {id: 'github-copilot', label: 'GitHub Copilot', sharedReader: true, alsoReadsClaude: true},
  {id: 'gemini-cli', label: 'Gemini CLI', sharedReader: true, alsoReadsClaude: false},
  {id: 'opencode', label: 'OpenCode', sharedReader: true, alsoReadsClaude: true},
];

const AGENT_ALIASES = {
  claude: 'claude-code',
  copilot: 'github-copilot',
  gemini: 'gemini-cli',
};

const NEXT_STEP = 'Next: start a new session in your agent (skills load when a session starts) and ask it to plan '
  + 'a big task, for example "plan this migration so each part runs in a new session".';

class UsageError extends Error {}

function usage() {
  return [
    `split-plan-skill ${VERSION}: install the split-plan-skill Agent Skill`,
    '',
    'Usage:',
    '  npx @shibbirweb/split-plan-skill          pick agents and scope from a list',
    '  npx @shibbirweb/split-plan-skill --agents codex,claude-code --scope project --yes',
    '',
    'Options:',
    '  --agents <list>  comma-separated agent ids, or "all":',
    `                   ${AGENTS.map(agent => agent.id).join(', ')}`,
    '  --scope <scope>  project (the folder from --dir) or user (your home folder)',
    '  --dir <folder>   project folder for --scope project (default: the current folder)',
    '  --yes, -y        ask nothing; needs --agents and --scope',
    '  --dry-run        print what would be written and write nothing',
    '  --force          replace an existing install that differs from this version, and remove',
    '                   an old split-plan install (0.1.0) from the same skills folders',
    '  --help, -h       show this help',
    '  --version, -v    print the version',
    '',
    'Where it installs:',
    '  Codex, Cursor, GitHub Copilot, Gemini CLI, OpenCode: .agents/skills/split-plan-skill/',
    '  Claude Code: .claude/skills/split-plan-skill/, a link to the .agents copy when another agent is picked too',
    '  The user scope uses the same folders inside your home folder.',
    '',
  ].join('\n');
}

function parseAgents(text) {
  const ids = [];
  text.split(',').map(part => part.trim().toLowerCase()).filter(Boolean).forEach(part => {
    if (part === 'all') {
      AGENTS.forEach(agent => ids.push(agent.id));
      return;
    }
    const id = AGENT_ALIASES[part] || part;
    if (!AGENTS.some(agent => agent.id === id)) {
      throw new UsageError(`unknown agent "${part}". Known agents: ${AGENTS.map(agent => agent.id).join(', ')}`);
    }
    ids.push(id);
  });
  if (ids.length === 0) {
    throw new UsageError('--agents needs at least one agent');
  }
  // Keep the table order and drop repeats, so the plan and report read the same every time.
  return AGENTS.map(agent => agent.id).filter(id => ids.includes(id));
}

function parseArgs(argv) {
  const opts = {
    agents: null,
    scope: null,
    dir: null,
    yes: false,
    dryRun: false,
    force: false,
    help: false,
    version: false,
  };
  for (let i = 0; i < argv.length; i++) {
    let name = argv[i];
    let inlineValue = null;
    const eq = name.indexOf('=');
    if (name.startsWith('--') && eq !== -1) {
      inlineValue = name.slice(eq + 1);
      name = name.slice(0, eq);
    }
    const takeValue = () => {
      if (inlineValue !== null) {
        return inlineValue;
      }
      if (i + 1 >= argv.length || argv[i + 1].startsWith('-')) {
        throw new UsageError(`${name} needs a value`);
      }
      i++;
      return argv[i];
    };
    switch (name) {
      case '--agents':
        opts.agents = parseAgents(takeValue());
        break;
      case '--scope': {
        const scope = takeValue().toLowerCase();
        if (scope !== 'project' && scope !== 'user') {
          throw new UsageError(`--scope must be "project" or "user", not "${scope}"`);
        }
        opts.scope = scope;
        break;
      }
      case '--dir':
        opts.dir = takeValue();
        break;
      case '--yes':
      case '-y':
        opts.yes = true;
        break;
      case '--dry-run':
        opts.dryRun = true;
        break;
      case '--force':
        opts.force = true;
        break;
      case '--help':
      case '-h':
        opts.help = true;
        break;
      case '--version':
      case '-v':
        opts.version = true;
        break;
      default:
        throw new UsageError(`unknown option "${argv[i]}"`);
    }
  }
  return opts;
}

// Works out the folders to write. One copy goes in .agents/skills/ when any picked agent reads it;
// Claude Code reads only .claude/skills/, so it gets a link to that copy, or its own copy when it is
// the only agent picked or links are not available (Windows).
function planInstall({agentIds, scope, projectDir, homeDir, platform}) {
  const base = scope === 'user' ? homeDir : projectDir;
  const picked = AGENTS.filter(agent => agentIds.includes(agent.id));
  const sharedAgents = picked.filter(agent => agent.sharedReader);
  const wantsClaude = picked.some(agent => agent.id === 'claude-code');
  const sharedTarget = path.join(base, SHARED_FOLDER, SKILL_NAME);
  const claudeTarget = path.join(base, CLAUDE_FOLDER, SKILL_NAME);
  const steps = [];
  if (sharedAgents.length > 0) {
    steps.push({kind: 'copy', target: sharedTarget, agents: sharedAgents.map(agent => agent.label)});
  }
  if (wantsClaude && sharedAgents.length > 0 && platform !== 'win32') {
    steps.push({
      kind: 'link',
      target: claudeTarget,
      linkTo: sharedTarget,
      linkText: path.relative(path.dirname(claudeTarget), sharedTarget),
      agents: ['Claude Code'],
    });
  } else if (wantsClaude) {
    steps.push({
      kind: 'copy',
      target: claudeTarget,
      agents: ['Claude Code'],
      note: sharedAgents.length > 0 ? 'links are not available on Windows, so Claude Code gets its own copy' : null,
    });
  }
  return {base, scope, picked, steps};
}

// Every file under the given entries, keyed by its path relative to root with "/" separators.
function listFiles(root, entries) {
  const files = new Map();
  const walk = (abs, rel) => {
    const stat = fs.statSync(abs);
    if (stat.isDirectory()) {
      fs.readdirSync(abs).forEach(name => {
        if (!IGNORED_NAMES.has(name)) {
          walk(path.join(abs, name), rel ? `${rel}/${name}` : name);
        }
      });
      return;
    }
    files.set(rel, abs);
  };
  entries.forEach(entry => walk(path.join(root, entry), entry));
  return files;
}

function sameTree(sourceFiles, targetDir) {
  let targetFiles;
  try {
    targetFiles = listFiles(targetDir, fs.readdirSync(targetDir).filter(name => !IGNORED_NAMES.has(name)));
  } catch (err) {
    return false;
  }
  if (targetFiles.size !== sourceFiles.size) {
    return false;
  }
  for (const [rel, abs] of sourceFiles) {
    const other = targetFiles.get(rel);
    if (!other || !fs.readFileSync(abs).equals(fs.readFileSync(other))) {
      return false;
    }
  }
  return true;
}

function describeExisting(target) {
  const stat = fs.lstatSync(target);
  if (stat.isSymbolicLink()) {
    return `a link to ${fs.readlinkSync(target)}`;
  }
  if (!stat.isDirectory()) {
    return 'a file, not a folder';
  }
  const skillFile = path.join(target, 'SKILL.md');
  if (fs.existsSync(skillFile) && /^name:\s*split-plan-skill\s*$/m.test(fs.readFileSync(skillFile, 'utf8'))) {
    return 'a different version or a changed copy of split-plan-skill';
  }
  return 'a folder that is not this skill';
}

// absent: nothing there. same: already this version (or a link to the planned copy). different: needs --force.
function inspectStep(step, sourceFiles) {
  let stat;
  try {
    stat = fs.lstatSync(step.target);
  } catch (err) {
    if (err.code === 'ENOENT') {
      return {state: 'absent'};
    }
    throw err;
  }
  if (step.kind === 'link' && stat.isSymbolicLink()) {
    const resolved = path.resolve(path.dirname(step.target), fs.readlinkSync(step.target));
    if (resolved === step.linkTo) {
      return {state: 'same'};
    }
  }
  if (sameTree(sourceFiles, step.target)) {
    return {state: 'same'};
  }
  return {state: 'different', detail: describeExisting(step.target)};
}

function removeExisting(target) {
  const stat = fs.lstatSync(target);
  if (stat.isDirectory() && !stat.isSymbolicLink()) {
    fs.rmSync(target, {recursive: true, force: true});
    return;
  }
  fs.unlinkSync(target);
}

function copySkill(sourceFiles, target) {
  sourceFiles.forEach((abs, rel) => {
    const dest = path.join(target, ...rel.split('/'));
    fs.mkdirSync(path.dirname(dest), {recursive: true});
    fs.copyFileSync(abs, dest);
  });
}

function displayPath(target, plan) {
  if (plan.scope === 'user') {
    return path.join('~', path.relative(plan.base, target));
  }
  return path.relative(plan.base, target) || '.';
}

function stepLine(step, plan, verb) {
  const where = displayPath(step.target, plan);
  const agents = `(${step.agents.join(', ')})`;
  if (step.kind === 'link') {
    return `  ${verb.padEnd(8)}${where} -> ${step.linkText}  ${agents}`;
  }
  return `  ${verb.padEnd(8)}${where}  ${agents}`;
}

function planHeader(plan) {
  const names = plan.picked.map(agent => agent.label).join(', ');
  const where = plan.scope === 'user' ? `user scope, ${plan.base}` : `project scope, ${plan.base}`;
  return `split-plan-skill ${VERSION} for ${names} (${where})`;
}

// Writes nothing; returns the lines to print and whether the install may go ahead.
function checkPlan(plan, sourceFiles, force) {
  const lines = [];
  const blocked = [];
  plan.steps.forEach(step => {
    step.existing = inspectStep(step, sourceFiles);
    if (step.existing.state === 'different' && !force) {
      blocked.push(`  ${displayPath(step.target, plan)} already exists: ${step.existing.detail}.`);
    }
  });
  if (blocked.length > 0) {
    lines.push('Nothing was written, because these folders already hold something else:');
    lines.push(...blocked);
    lines.push('Run again with --force to replace them, or move them away first.');
  }
  return {ok: blocked.length === 0, lines};
}

function skillNameIn(folder) {
  const skillFile = path.join(folder, 'SKILL.md');
  if (!fs.existsSync(skillFile)) {
    return null;
  }
  const match = /^name:\s*(\S+)\s*$/m.exec(fs.readFileSync(skillFile, 'utf8'));
  return match ? match[1] : null;
}

// Old installs under the 0.1.0 name in both skills folders of the scope: a folder whose SKILL.md
// is named split-plan, or a link to this skill (or a link that points nowhere any more).
function findOldInstalls(plan) {
  const found = [];
  [SHARED_FOLDER, CLAUDE_FOLDER].forEach(folder => {
    const target = path.join(plan.base, folder, OLD_SKILL_NAME);
    let stat;
    try {
      stat = fs.lstatSync(target);
    } catch (err) {
      return;
    }
    const name = skillNameIn(target);
    if (stat.isSymbolicLink()) {
      if (!fs.existsSync(target) || name === OLD_SKILL_NAME || name === SKILL_NAME) {
        found.push({target, kind: 'link'});
      }
      return;
    }
    if (stat.isDirectory() && name === OLD_SKILL_NAME) {
      found.push({target, kind: 'folder'});
    }
  });
  return found;
}

function oldInstallLines(plan, oldInstalls, force, dryRun) {
  if (oldInstalls.length === 0) {
    return [];
  }
  const where = old => `${displayPath(old.target, plan)} (${old.kind === 'link' ? 'a link' : 'a copy'})`;
  if (force) {
    const verb = dryRun ? 'remove' : 'removed';
    return oldInstalls.map(old => `  ${verb.padEnd(8)}${where(old)}, the old ${OLD_SKILL_NAME} install`);
  }
  return [
    `Found the old ${OLD_SKILL_NAME} install (version 0.1.0), which agents would load next to ${SKILL_NAME}:`,
    ...oldInstalls.map(old => `  ${where(old)}`),
    'Remove it yourself, or run again with --force to remove it.',
  ];
}

function previewLines(plan) {
  return plan.steps.map(step => {
    if (step.existing.state === 'same') {
      return stepLine(step, plan, 'keep');
    }
    const verb = step.kind === 'link' ? 'link' : 'copy';
    if (step.existing.state === 'different') {
      return stepLine(step, plan, 'replace') + `, with a ${verb}`;
    }
    return stepLine(step, plan, verb) + (step.note ? `, ${step.note}` : '');
  });
}

function applyPlan(plan, sourceFiles) {
  const lines = [];
  plan.steps.forEach(step => {
    if (step.existing.state === 'same') {
      lines.push(stepLine(step, plan, 'kept') + ', already this version');
      return;
    }
    if (step.existing.state === 'different') {
      removeExisting(step.target);
    }
    fs.mkdirSync(path.dirname(step.target), {recursive: true});
    if (step.kind === 'link') {
      try {
        fs.symlinkSync(step.linkText, step.target, 'dir');
        lines.push(stepLine(step, plan, 'linked'));
        return;
      } catch (err) {
        copySkill(sourceFiles, step.target);
        const copied = {...step, kind: 'copy'};
        lines.push(stepLine(copied, plan, 'copied') + `, because the link failed (${err.code || err.message})`);
        lines.push('  Claude Code has its own copy: update both folders together.');
        return;
      }
    }
    copySkill(sourceFiles, step.target);
    lines.push(stepLine(step, plan, 'copied') + (step.note ? `, ${step.note}` : ''));
  });
  return lines;
}

function closingNotes(plan) {
  const notes = [];
  const linked = plan.steps.some(step => step.kind === 'link');
  const doubled = plan.picked.filter(agent => agent.id !== 'claude-code' && agent.alsoReadsClaude);
  if (linked && doubled.length > 0) {
    const names = doubled.map(agent => agent.label).join(', ');
    const verb = doubled.length === 1 ? 'reads' : 'read';
    notes.push(`${names} also ${verb} .claude/skills/ and may list split-plan-skill twice. That is harmless.`);
  }
  return notes;
}

// One list prompt, shared by the agent checkboxes (multi) and the scope choice (single).
function listReducer(state, action) {
  const count = state.picked.length;
  switch (action) {
    case 'up':
      return {...state, cursor: (state.cursor - 1 + count) % count, error: null};
    case 'down':
      return {...state, cursor: (state.cursor + 1) % count, error: null};
    case 'toggle': {
      if (!state.multi) {
        return {...state, picked: state.picked.map((_, i) => i === state.cursor), done: true};
      }
      const picked = state.picked.slice();
      picked[state.cursor] = !picked[state.cursor];
      return {...state, picked, error: null};
    }
    case 'all': {
      if (!state.multi) {
        return state;
      }
      const every = state.picked.every(Boolean);
      return {...state, picked: state.picked.map(() => !every), error: null};
    }
    case 'confirm':
      if (!state.multi) {
        return {...state, picked: state.picked.map((_, i) => i === state.cursor), done: true};
      }
      if (!state.picked.some(Boolean)) {
        return {...state, error: 'Nothing picked yet: press space to pick an agent, or a to pick all.'};
      }
      return {...state, done: true};
    case 'cancel':
      return {...state, cancelled: true};
    default:
      return state;
  }
}

function keyAction(str, key) {
  const name = key && key.name;
  if (key && key.ctrl && name === 'c') {
    return 'cancel';
  }
  if (name === 'up' || name === 'k') {
    return 'up';
  }
  if (name === 'down' || name === 'j') {
    return 'down';
  }
  if (name === 'space') {
    return 'toggle';
  }
  if (name === 'a') {
    return 'all';
  }
  if (name === 'return' || name === 'enter') {
    return 'confirm';
  }
  if (name === 'escape' || name === 'q') {
    return 'cancel';
  }
  return null;
}

const useColor = () => process.stdout.isTTY && !process.env.NO_COLOR;
const paint = (code, text) => (useColor() ? `\x1b[${code}m${text}\x1b[0m` : text);

function renderList(title, hint, items, state) {
  const lines = [`${paint('1', title)} ${paint('2', hint)}`];
  items.forEach((item, i) => {
    const pointer = i === state.cursor ? paint('36', '>') : ' ';
    const mark = state.multi ? (state.picked[i] ? paint('32', '[x]') : '[ ]') + ' ' : '';
    const label = i === state.cursor ? paint('36', item) : item;
    lines.push(`${pointer} ${mark}${label}`);
  });
  lines.push(state.error ? paint('33', state.error) : '');
  return lines;
}

// Rows the lines take on screen, counting long lines that wrap, so a redraw clears all of them.
function screenRows(lines, columns) {
  const width = columns > 0 ? columns : 80;
  return lines.reduce((rows, line) => {
    const visible = line.replace(/\x1b\[[0-9;?]*[A-Za-z]/g, '').length;
    return rows + Math.max(1, Math.ceil(visible / width));
  }, 0);
}

// Reads keys until a choice is made; resolves to the picked indexes, or null when cancelled.
function promptList({title, hint, items, multi, initial}) {
  return new Promise(resolve => {
    const stdin = process.stdin;
    const stdout = process.stdout;
    let state = {
      cursor: 0,
      picked: items.map((_, i) => (initial || []).includes(i)),
      multi,
      error: null,
      done: false,
      cancelled: false,
    };
    let drawn = 0;
    const draw = () => {
      const lines = renderList(title, hint, items, state);
      if (drawn > 0) {
        stdout.write(`\x1b[${drawn}A\x1b[0J`);
      }
      stdout.write(lines.join('\n') + '\n');
      drawn = screenRows(lines, stdout.columns);
    };
    const onKey = (str, key) => {
      const action = keyAction(str, key);
      if (!action) {
        return;
      }
      state = listReducer(state, action);
      draw();
      if (state.done || state.cancelled) {
        stdin.removeListener('keypress', onKey);
        stdin.setRawMode(false);
        stdin.pause();
        stdout.write('\x1b[?25h');
        resolve(state.cancelled ? null : state.picked.map((on, i) => (on ? i : -1)).filter(i => i >= 0));
      }
    };
    readline.emitKeypressEvents(stdin);
    stdin.setRawMode(true);
    stdin.resume();
    stdout.write('\x1b[?25l');
    stdin.on('keypress', onKey);
    draw();
  });
}

function promptYesNo(question) {
  return new Promise(resolve => {
    const stdin = process.stdin;
    process.stdout.write(`${question} ${paint('2', '(Y/n)')} `);
    const onKey = (str, key) => {
      const name = key && key.name;
      let answer = null;
      if (name === 'y' || name === 'return' || name === 'enter') {
        answer = true;
      } else if (name === 'n' || name === 'escape' || (key && key.ctrl && name === 'c')) {
        answer = false;
      }
      if (answer === null) {
        return;
      }
      stdin.removeListener('keypress', onKey);
      stdin.setRawMode(false);
      stdin.pause();
      process.stdout.write(answer ? 'yes\n' : 'no\n');
      resolve(answer);
    };
    readline.emitKeypressEvents(stdin);
    stdin.setRawMode(true);
    stdin.resume();
    stdin.on('keypress', onKey);
  });
}

async function main(argv) {
  const out = text => process.stdout.write(text + '\n');
  const err = text => process.stderr.write(text + '\n');
  let opts;
  try {
    opts = parseArgs(argv);
  } catch (error) {
    if (error instanceof UsageError) {
      err(`split-plan-skill: ${error.message}`);
      err('Run with --help to see the options.');
      return 1;
    }
    throw error;
  }
  if (opts.help) {
    out(usage());
    return 0;
  }
  if (opts.version) {
    out(VERSION);
    return 0;
  }

  const hasTerminal = Boolean(process.stdin.isTTY && process.stdout.isTTY);
  const interactive = hasTerminal && !opts.yes;
  if (!interactive) {
    if (!hasTerminal && !opts.agents && !opts.scope) {
      err('split-plan-skill: no terminal to ask in, and no --agents or --scope given.\n');
      err(usage());
      return 1;
    }
    const missing = [!opts.agents && '--agents', !opts.scope && '--scope'].filter(Boolean);
    if (missing.length > 0) {
      err(`split-plan-skill: missing ${missing.join(' and ')}. Without questions, give both --agents and --scope.`);
      err('Run with --help to see the options.');
      return 1;
    }
  }

  const homeDir = os.homedir();
  const projectDir = path.resolve(opts.dir || process.cwd());
  const platform = process.platform;

  let agentIds = opts.agents;
  if (!agentIds) {
    const picked = await promptList({
      title: 'Which agents should get split-plan-skill?',
      hint: '(arrows or j/k to move, space to pick, a for all, enter to confirm)',
      items: AGENTS.map(agent => agent.label),
      multi: true,
      initial: [],
    });
    if (!picked) {
      err('Cancelled. Nothing was written.');
      return 130;
    }
    agentIds = picked.map(i => AGENTS[i].id);
  }

  let scope = opts.scope;
  if (!scope) {
    const folders = which => {
      const plan = planInstall({agentIds, scope: which, projectDir, homeDir, platform});
      return plan.steps.map(step => displayPath(step.target, plan)).join(' and ');
    };
    const picked = await promptList({
      title: `Install for this project (${projectDir}) or for your user account (every project)?`,
      hint: '(arrows to move, enter to pick)',
      items: [
        `This project: ${folders('project')}`,
        `Your user account: ${folders('user')}`,
      ],
      multi: false,
    });
    if (!picked) {
      err('Cancelled. Nothing was written.');
      return 130;
    }
    scope = picked[0] === 0 ? 'project' : 'user';
  }

  if (scope === 'project' && !(fs.existsSync(projectDir) && fs.statSync(projectDir).isDirectory())) {
    err(`split-plan-skill: the project folder ${projectDir} does not exist.`);
    return 1;
  }
  if (scope === 'user' && opts.dir) {
    err('split-plan-skill: --dir applies to the project scope only; it is ignored for the user scope.');
  }
  if (!fs.existsSync(path.join(PACKAGE_ROOT, 'SKILL.md'))) {
    err(`split-plan-skill: SKILL.md is missing from ${PACKAGE_ROOT}; the package looks broken.`);
    return 1;
  }

  const sourceFiles = listFiles(PACKAGE_ROOT, SKILL_FILES);
  const plan = planInstall({agentIds, scope, projectDir, homeDir, platform});
  out(planHeader(plan));
  const check = checkPlan(plan, sourceFiles, opts.force);
  if (!check.ok) {
    check.lines.forEach(err);
    return 1;
  }

  const oldInstalls = findOldInstalls(plan);
  if (opts.dryRun) {
    previewLines(plan).forEach(out);
    oldInstallLines(plan, oldInstalls, opts.force, true).forEach(out);
    out('Dry run: nothing was written.');
    return 0;
  }
  if (interactive) {
    previewLines(plan).forEach(out);
    oldInstallLines(plan, oldInstalls, opts.force, true).forEach(out);
    const go = await promptYesNo('Install?');
    if (!go) {
      out('Nothing was written.');
      return 0;
    }
  }
  applyPlan(plan, sourceFiles).forEach(out);
  if (opts.force) {
    oldInstalls.forEach(old => removeExisting(old.target));
  }
  oldInstallLines(plan, oldInstalls, opts.force, false).forEach(out);
  closingNotes(plan).forEach(out);
  out('');
  out(NEXT_STEP);
  return 0;
}

if (require.main === module) {
  main(process.argv.slice(2)).then(
    code => {
      process.exitCode = code;
    },
    error => {
      if (process.stdout.isTTY) {
        process.stdout.write('\x1b[?25h');
      }
      process.stderr.write(`split-plan-skill: ${error.message}\n`);
      process.exitCode = 1;
    },
  );
}

module.exports = {
  AGENTS,
  SKILL_FILES,
  parseArgs,
  parseAgents,
  planInstall,
  listReducer,
  keyAction,
  UsageError,
};
