#!/usr/bin/env node
// Runs the npx installer (bin/split-plan-skill.js) against temporary project and home folders.
// Usage: node tests/installer.test.js
// Every run gets a fake HOME inside a temporary folder that is removed at the end, so the real
// home folder is never touched.
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const {spawnSync} = require('child_process');

const ROOT = path.join(__dirname, '..');
const BIN = path.join(ROOT, 'bin', 'split-plan-skill.js');
const VALIDATOR_NAME = path.join('scripts', 'validate_plan.js');
const PKG = JSON.parse(fs.readFileSync(path.join(ROOT, 'package.json'), 'utf8'));
const installer = require(BIN);
const TMP = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'split-plan-skill-installer-')));

const SHARED = path.join('.agents', 'skills', 'split-plan-skill');
const CLAUDE = path.join('.claude', 'skills', 'split-plan-skill');
const OLD_SHARED = path.join('.agents', 'skills', 'split-plan');
const OLD_CLAUDE = path.join('.claude', 'skills', 'split-plan');

let failures = 0;
let counter = 0;

function report(name, ok, output) {
  console.log(`${ok ? 'pass' : 'FAIL'}  ${name}`);
  if (!ok) {
    failures++;
    console.log(String(output || '').trim().split('\n').map(l => '      ' + l).join('\n'));
  }
}

// A fresh project folder and fake home folder for one case.
function sandbox() {
  counter++;
  const base = path.join(TMP, `case-${counter}`);
  const project = path.join(base, 'project');
  const home = path.join(base, 'home');
  fs.mkdirSync(project, {recursive: true});
  fs.mkdirSync(home, {recursive: true});
  return {project, home};
}

// Runs the installer with no terminal attached (stdin, stdout and stderr are pipes).
function run(args, box) {
  const env = {...process.env, HOME: box.home, USERPROFILE: box.home, NO_COLOR: '1'};
  const res = spawnSync(process.execPath, [BIN, ...args], {cwd: box.project, env, encoding: 'utf8', input: ''});
  return {code: res.status, output: (res.stdout || '') + (res.stderr || '')};
}

function listTree(dir) {
  if (!fs.existsSync(dir)) {
    return [];
  }
  const found = [];
  const walk = (abs, rel) => {
    fs.readdirSync(abs).forEach(name => {
      const full = path.join(abs, name);
      const relName = rel ? `${rel}/${name}` : name;
      const stat = fs.lstatSync(full);
      if (stat.isDirectory()) {
        walk(full, relName);
        return;
      }
      found.push(stat.isSymbolicLink() ? `${relName} -> ${fs.readlinkSync(full)}` : relName);
    });
  };
  walk(dir, '');
  return found.sort();
}

function exists(target) {
  try {
    fs.lstatSync(target);
    return true;
  } catch (err) {
    return false;
  }
}

// What a 0.1.0 install left behind: a copy named split-plan and a Claude Code link to it.
function makeOldInstall(base) {
  fs.mkdirSync(path.join(base, OLD_SHARED), {recursive: true});
  fs.writeFileSync(path.join(base, OLD_SHARED, 'SKILL.md'), '---\nname: split-plan\ndescription: old\n---\n');
  fs.mkdirSync(path.dirname(path.join(base, OLD_CLAUDE)), {recursive: true});
  fs.symlinkSync(path.join('..', '..', OLD_SHARED), path.join(base, OLD_CLAUDE), 'dir');
}

function isRealFolder(target) {
  return fs.existsSync(target) && fs.lstatSync(target).isDirectory() && !fs.lstatSync(target).isSymbolicLink();
}

function check(name, fn) {
  let result;
  try {
    result = fn();
  } catch (error) {
    report(name, false, error.stack);
    return;
  }
  report(name, result.ok, result.output);
}

const AGENT_FOLDERS = {
  'claude-code': CLAUDE,
  'codex': SHARED,
  'cursor': SHARED,
  'github-copilot': SHARED,
  'gemini-cli': SHARED,
  'opencode': SHARED,
};

try {
  check('package.json has no dependencies and ships the skill files plus bin/', () => {
    const noDeps = ['dependencies', 'devDependencies', 'peerDependencies', 'optionalDependencies']
      .every(key => !PKG[key] || Object.keys(PKG[key]).length === 0);
    const files = PKG.files.map(entry => entry.replace(/\/$/, '')).sort();
    const expected = installer.SKILL_FILES.concat('bin').sort();
    return {
      ok: noDeps
        && JSON.stringify(files) === JSON.stringify(expected)
        && JSON.stringify(PKG.bin) === JSON.stringify({'split-plan-skill': 'bin/split-plan-skill.js'})
        && PKG.name === '@shibbirweb/split-plan-skill',
      output: `files ${JSON.stringify(files)}, expected ${JSON.stringify(expected)}, bin ${JSON.stringify(PKG.bin)}`,
    };
  });

  check('--help prints usage and exits 0', () => {
    const res = run(['--help'], sandbox());
    return {ok: res.code === 0 && res.output.includes('Usage:') && res.output.includes('--agents'), output: res.output};
  });

  check('--version prints the package version', () => {
    const res = run(['--version'], sandbox());
    return {ok: res.code === 0 && res.output.trim() === PKG.version, output: res.output};
  });

  check('no terminal and no flags prints help and exits 1', () => {
    const res = run([], sandbox());
    return {ok: res.code === 1 && res.output.includes('Usage:'), output: res.output};
  });

  check('--agents without --scope and no terminal exits 1 naming --scope', () => {
    const res = run(['--agents', 'codex'], sandbox());
    return {ok: res.code === 1 && res.output.includes('missing --scope'), output: res.output};
  });

  check('unknown agent exits 1', () => {
    const res = run(['--agents', 'notepad', '--scope', 'project', '--yes'], sandbox());
    return {ok: res.code === 1 && res.output.includes('unknown agent "notepad"'), output: res.output};
  });

  check('bad --scope exits 1', () => {
    const res = run(['--agents', 'codex', '--scope', 'global', '--yes'], sandbox());
    return {ok: res.code === 1 && res.output.includes('--scope must be'), output: res.output};
  });

  Object.keys(AGENT_FOLDERS).forEach(id => {
    check(`dry run for ${id} alone names ${AGENT_FOLDERS[id]} and writes nothing`, () => {
      const box = sandbox();
      const res = run(['--agents', id, '--scope', 'project', '--yes', '--dry-run'], box);
      const other = AGENT_FOLDERS[id] === CLAUDE ? SHARED : CLAUDE;
      const ok = res.code === 0
        && res.output.includes(`copy    ${AGENT_FOLDERS[id]}`)
        && !res.output.includes(other)
        && res.output.includes('Dry run: nothing was written.')
        && listTree(box.project).length === 0
        && listTree(box.home).length === 0;
      return {ok, output: res.output};
    });
  });

  check('dry run for the user scope names folders under ~ and writes nothing', () => {
    const box = sandbox();
    const res = run(['--agents', 'gemini-cli,claude-code', '--scope', 'user', '--yes', '--dry-run'], box);
    const ok = res.code === 0
      && res.output.includes(`copy    ${path.join('~', SHARED)}`)
      && res.output.includes(`link    ${path.join('~', CLAUDE)} -> ../../.agents/skills/split-plan-skill`)
      && listTree(box.home).length === 0;
    return {ok, output: res.output};
  });

  check('one agent (Codex) installs one copy in .agents/skills with only the skill files', () => {
    const box = sandbox();
    const res = run(['--agents', 'codex', '--scope', 'project', '--yes'], box);
    const tree = listTree(path.join(box.project, SHARED));
    const ok = res.code === 0
      && tree.includes('SKILL.md')
      && tree.includes('scripts/validate_plan.js')
      && tree.includes('assets/readme-template.md')
      && tree.includes('references/advisor.md')
      && tree.includes('examples/sample-plan/README.md')
      && tree.includes('LICENSE')
      && !tree.some(file => /^(bin|tests|evals|\.github)\//.test(file) || file === 'package.json')
      && !fs.existsSync(path.join(box.project, '.claude'))
      && res.output.includes('Next: start a new session');
    return {ok, output: res.output + '\n' + tree.join('\n')};
  });

  check('the installed validator runs from the copy on the installed sample plan', () => {
    const box = sandbox();
    run(['--agents', 'opencode', '--scope', 'project', '--yes'], box);
    const validator = path.join(box.project, SHARED, VALIDATOR_NAME);
    const installedSample = path.join(box.project, SHARED, 'examples', 'sample-plan');
    const res = spawnSync(process.execPath, [validator, installedSample], {encoding: 'utf8'});
    return {ok: res.status === 0 && res.stdout.startsWith('OK'), output: res.stdout + res.stderr};
  });

  check('Claude Code alone gets a plain copy in .claude/skills and no .agents folder', () => {
    const box = sandbox();
    const res = run(['--agents', 'claude-code', '--scope', 'project', '--yes'], box);
    const target = path.join(box.project, CLAUDE);
    const ok = res.code === 0
      && isRealFolder(target)
      && fs.existsSync(path.join(target, 'SKILL.md'))
      && !fs.existsSync(path.join(box.project, '.agents'));
    return {ok, output: res.output};
  });

  check('Claude Code plus Codex: one copy in .agents/skills, .claude/skills/split-plan-skill links to it', () => {
    const box = sandbox();
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes'], box);
    const link = path.join(box.project, CLAUDE);
    const ok = res.code === 0
      && isRealFolder(path.join(box.project, SHARED))
      && fs.lstatSync(link).isSymbolicLink()
      && fs.readlinkSync(link) === path.join('..', '..', '.agents', 'skills', 'split-plan-skill')
      && fs.readFileSync(path.join(link, 'SKILL.md'), 'utf8').includes('name: split-plan-skill')
      && res.output.includes('linked');
    return {ok, output: res.output + '\n' + listTree(box.project).join('\n')};
  });

  check('user scope with a fake HOME writes under that HOME only, and notes the double listing', () => {
    const box = sandbox();
    const res = run(['--agents', 'cursor,claude-code', '--scope', 'user', '--yes'], box);
    const ok = res.code === 0
      && isRealFolder(path.join(box.home, SHARED))
      && fs.lstatSync(path.join(box.home, CLAUDE)).isSymbolicLink()
      && listTree(box.project).length === 0
      && res.output.includes('Cursor also reads .claude/skills/ and may list split-plan-skill twice');
    return {ok, output: res.output};
  });

  check('running the same install again keeps it and exits 0', () => {
    const box = sandbox();
    run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes'], box);
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes'], box);
    const ok = res.code === 0 && (res.output.match(/already this version/g) || []).length === 2;
    return {ok, output: res.output};
  });

  check('an existing different install is refused without --force and left as it was', () => {
    const box = sandbox();
    run(['--agents', 'codex', '--scope', 'project', '--yes'], box);
    const skillFile = path.join(box.project, SHARED, 'SKILL.md');
    fs.appendFileSync(skillFile, '\nlocal change\n');
    const dry = run(['--agents', 'codex', '--scope', 'project', '--yes', '--dry-run'], box);
    const res = run(['--agents', 'codex', '--scope', 'project', '--yes'], box);
    const ok = dry.code === 1
      && res.code === 1
      && res.output.includes('a different version or a changed copy of split-plan-skill')
      && res.output.includes('--force')
      && fs.readFileSync(skillFile, 'utf8').includes('local change');
    return {ok, output: dry.output + '\n' + res.output};
  });

  check('a folder that is not this skill is refused, and nothing else is written', () => {
    const box = sandbox();
    fs.mkdirSync(path.join(box.project, CLAUDE), {recursive: true});
    fs.writeFileSync(path.join(box.project, CLAUDE, 'notes.txt'), 'mine\n');
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes'], box);
    const ok = res.code === 1
      && res.output.includes('a folder that is not this skill')
      && !fs.existsSync(path.join(box.project, '.agents'));
    return {ok, output: res.output};
  });

  check('--force replaces a different install', () => {
    const box = sandbox();
    run(['--agents', 'codex', '--scope', 'project', '--yes'], box);
    const skillFile = path.join(box.project, SHARED, 'SKILL.md');
    fs.appendFileSync(skillFile, '\nlocal change\n');
    fs.writeFileSync(path.join(box.project, SHARED, 'extra.md'), 'extra\n');
    const res = run(['--agents', 'codex', '--scope', 'project', '--yes', '--force'], box);
    const ok = res.code === 0
      && !fs.readFileSync(skillFile, 'utf8').includes('local change')
      && !fs.existsSync(path.join(box.project, SHARED, 'extra.md'));
    return {ok, output: res.output};
  });

  check('--force turns an old Claude Code copy into a link when Codex is added', () => {
    const box = sandbox();
    run(['--agents', 'claude-code', '--scope', 'project', '--yes'], box);
    fs.appendFileSync(path.join(box.project, CLAUDE, 'SKILL.md'), '\nold\n');
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes', '--force'], box);
    const ok = res.code === 0 && fs.lstatSync(path.join(box.project, CLAUDE)).isSymbolicLink();
    return {ok, output: res.output};
  });

  check('an old split-plan install is reported without --force and left as it was', () => {
    const box = sandbox();
    makeOldInstall(box.project);
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes'], box);
    const ok = res.code === 0
      && res.output.includes('Found the old split-plan install')
      && res.output.includes(`${OLD_SHARED} (a copy)`)
      && res.output.includes(`${OLD_CLAUDE} (a link)`)
      && res.output.includes('--force')
      && exists(path.join(box.project, OLD_SHARED, 'SKILL.md'))
      && fs.lstatSync(path.join(box.project, OLD_CLAUDE)).isSymbolicLink()
      && isRealFolder(path.join(box.project, SHARED));
    return {ok, output: res.output};
  });

  check('a dry run with --force names the old split-plan install of that scope only, and writes nothing', () => {
    const box = sandbox();
    makeOldInstall(box.project);
    const res = run(['--agents', 'codex', '--scope', 'user', '--dir', box.project, '--yes', '--dry-run'], box);
    const projectRes = run(['--agents', 'codex', '--scope', 'project', '--yes', '--dry-run', '--force'], box);
    const ok = res.code === 0
      && !res.output.includes('split-plan (')
      && projectRes.code === 0
      && projectRes.output.includes(`remove  ${OLD_SHARED} (a copy), the old split-plan install`)
      && projectRes.output.includes(`remove  ${OLD_CLAUDE} (a link), the old split-plan install`)
      && exists(path.join(box.project, OLD_SHARED))
      && exists(path.join(box.project, OLD_CLAUDE))
      && !exists(path.join(box.project, SHARED));
    return {ok, output: res.output + '\n' + projectRes.output};
  });

  check('--force removes the old split-plan folder and link and says what it removed', () => {
    const box = sandbox();
    makeOldInstall(box.project);
    const res = run(['--agents', 'claude-code,codex', '--scope', 'project', '--yes', '--force'], box);
    const ok = res.code === 0
      && res.output.includes(`removed ${OLD_SHARED} (a copy), the old split-plan install`)
      && res.output.includes(`removed ${OLD_CLAUDE} (a link), the old split-plan install`)
      && !exists(path.join(box.project, OLD_SHARED))
      && !exists(path.join(box.project, OLD_CLAUDE))
      && isRealFolder(path.join(box.project, SHARED))
      && fs.lstatSync(path.join(box.project, CLAUDE)).isSymbolicLink();
    return {ok, output: res.output + '\n' + listTree(box.project).join('\n')};
  });

  check('a split-plan folder that is not the old skill is never reported or removed', () => {
    const box = sandbox();
    fs.mkdirSync(path.join(box.project, OLD_SHARED), {recursive: true});
    fs.writeFileSync(path.join(box.project, OLD_SHARED, 'notes.txt'), 'mine\n');
    const res = run(['--agents', 'codex', '--scope', 'project', '--yes', '--force'], box);
    const ok = res.code === 0
      && !res.output.includes('old split-plan')
      && exists(path.join(box.project, OLD_SHARED, 'notes.txt'));
    return {ok, output: res.output};
  });

  check('--dir installs into another folder', () => {
    const box = sandbox();
    const other = path.join(box.project, 'nested', 'repo');
    fs.mkdirSync(other, {recursive: true});
    const res = run(['--agents', 'gemini-cli', '--scope', 'project', '--dir', other, '--yes'], box);
    const ok = res.code === 0 && fs.existsSync(path.join(other, SHARED, 'SKILL.md'));
    return {ok, output: res.output};
  });

  check('a missing --dir folder exits 1', () => {
    const box = sandbox();
    const res = run(['--agents', 'codex', '--scope', 'project', '--dir', path.join(box.project, 'nope'), '--yes'], box);
    return {ok: res.code === 1 && res.output.includes('does not exist'), output: res.output};
  });

  check('on Windows Claude Code gets its own copy instead of a link', () => {
    const plan = installer.planInstall({
      agentIds: ['claude-code', 'codex'],
      scope: 'project',
      projectDir: path.join(TMP, 'win'),
      homeDir: path.join(TMP, 'win-home'),
      platform: 'win32',
    });
    const kinds = plan.steps.map(step => step.kind).join(',');
    return {ok: kinds === 'copy,copy' && /Windows/.test(plan.steps[1].note), output: kinds};
  });

  check('agent list parsing: aliases, all, order and repeats', () => {
    const ids = installer.parseAgents('copilot, Claude ,codex,codex');
    const all = installer.parseAgents('all');
    const ok = ids.join(',') === 'claude-code,codex,github-copilot'
      && all.length === installer.AGENTS.length;
    return {ok, output: ids.join(',')};
  });

  check('checkbox keys: move, toggle, all, and enter with nothing picked', () => {
    let state = {cursor: 0, picked: [false, false, false], multi: true, error: null};
    state = installer.listReducer(state, 'confirm');
    const warned = Boolean(state.error) && !state.done;
    state = installer.listReducer(state, 'up');
    const wrapped = state.cursor === 2;
    state = installer.listReducer(state, 'toggle');
    const toggled = state.picked.join(',') === 'false,false,true';
    state = installer.listReducer(state, 'all');
    const allOn = state.picked.every(Boolean);
    state = installer.listReducer(state, 'all');
    const allOff = state.picked.every(on => !on);
    state = installer.listReducer(installer.listReducer(state, 'down'), 'toggle');
    state = installer.listReducer(state, 'confirm');
    const ok = warned && wrapped && toggled && allOn && allOff
      && state.done && state.picked.join(',') === 'true,false,false';
    return {ok, output: JSON.stringify(state)};
  });

  check('scope list: enter picks the highlighted line', () => {
    let state = {cursor: 0, picked: [false, false], multi: false, error: null};
    state = installer.listReducer(installer.listReducer(state, 'down'), 'confirm');
    return {ok: state.done && state.picked.join(',') === 'false,true', output: JSON.stringify(state)};
  });

  check('key names map to list actions', () => {
    const map = [
      [{name: 'up'}, 'up'],
      [{name: 'k'}, 'up'],
      [{name: 'down'}, 'down'],
      [{name: 'j'}, 'down'],
      [{name: 'space'}, 'toggle'],
      [{name: 'a'}, 'all'],
      [{name: 'return'}, 'confirm'],
      [{name: 'c', ctrl: true}, 'cancel'],
      [{name: 'x'}, null],
    ];
    const wrong = map.filter(([key, action]) => installer.keyAction('', key) !== action);
    return {ok: wrong.length === 0, output: JSON.stringify(wrong)};
  });
} finally {
  fs.rmSync(TMP, {recursive: true, force: true});
}

console.log(failures ? `\n${failures} test(s) failed` : '\nall tests passed');
process.exit(failures ? 1 : 0);
