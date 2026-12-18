#!/usr/bin/env node
// Runs .github/scripts/changelog-section.js against small changelogs in a temporary folder,
// and checks the repository's own CHANGELOG.md for the package.json version.
// Usage: node tests/changelog.test.js
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const {spawnSync} = require('child_process');

const ROOT = path.join(__dirname, '..');
const SCRIPT = path.join(ROOT, '.github', 'scripts', 'changelog-section.js');
const PKG = JSON.parse(fs.readFileSync(path.join(ROOT, 'package.json'), 'utf8'));
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'split-plan-skill-changelog-'));

let failures = 0;
let counter = 0;

function report(name, ok, output) {
  console.log(`${ok ? 'pass' : 'FAIL'}  ${name}`);
  if (!ok) {
    failures++;
    console.log(String(output || '').trim().split('\n').map(l => '      ' + l).join('\n'));
  }
}

// Writes a changelog to a fresh file and runs the script on it with the given arguments.
function run(text, args) {
  let file = null;
  if (text !== null) {
    counter++;
    file = path.join(TMP, `CHANGELOG-${counter}.md`);
    fs.writeFileSync(file, text);
  }
  const fileArgs = file ? ['--file', file] : [];
  const res = spawnSync(process.execPath, [SCRIPT, ...args, ...fileArgs], {encoding: 'utf8'});
  return {code: res.status, stdout: res.stdout || '', output: (res.stdout || '') + (res.stderr || '')};
}

function expectSection(name, text, version, wanted) {
  const res = run(text, [version]);
  report(name, res.code === 0 && res.stdout === wanted, res.output);
}

function expectFail(name, text, args, needle, code = 1) {
  const res = run(text, args);
  report(name, res.code === code && res.output.includes(needle), res.output);
}

function expectOk(name, text, args) {
  const res = run(text, args);
  report(name, res.code === 0 && res.output.startsWith('OK'), res.output);
}

const CHANGELOG = [
  '# Changelog',
  '',
  'Format: one `## [X.Y.Z] - YYYY-MM-DD` section per version.',
  '',
  '## [Unreleased]',
  '',
  '### Fixes',
  '',
  '- A fix not released yet.',
  '',
  '## [0.3.0]',
  '',
  '### Features',
  '',
  '- Undated feature.',
  '',
  '## [0.2.0] - 2026-12-10',
  '',
  '### Features',
  '',
  '- Second feature.',
  '',
  '### Fixes',
  '',
  '- Second fix.',
  '',
  '## [0.1.0] - 2026-12-04',
  '',
  '### Features',
  '',
  '- First feature.',
  '',
].join('\n');

try {
  expectSection('dated section prints its body without the heading', CHANGELOG, '0.2.0',
    '### Features\n\n- Second feature.\n\n### Fixes\n\n- Second fix.\n');

  expectSection('section heading without a date is found', CHANGELOG, '0.3.0',
    '### Features\n\n- Undated feature.\n');

  expectSection('last section in the file is found', CHANGELOG, '0.1.0',
    '### Features\n\n- First feature.\n');

  expectSection('a leading v in the version is accepted', CHANGELOG, 'v0.1.0',
    '### Features\n\n- First feature.\n');

  expectSection('link definitions after the last section are left out',
    CHANGELOG + '\n[0.1.0]: https://example.com/releases/v0.1.0\n', '0.1.0',
    '### Features\n\n- First feature.\n');

  expectFail('missing section fails', CHANGELOG, ['0.4.0'], 'no "## [0.4.0] - YYYY-MM-DD" section');

  expectFail('empty section fails',
    CHANGELOG.replace('- Second feature.', '').replace('- Second fix.', ''), ['0.2.0'], 'the 0.2.0 section is empty');

  expectFail('section with only blank lines fails',
    '# Changelog\n\n## [1.0.0] - 2026-12-04\n\n\n', ['1.0.0'], 'the 1.0.0 section is empty');

  expectOk('--check passes on a well formed changelog', CHANGELOG, ['0.2.0', '--check']);

  expectFail('--check fails on a missing section', CHANGELOG, ['0.4.0', '--check'], 'no "## [0.4.0]');

  expectFail('--check fails when versions are not newest first',
    CHANGELOG.replace('## [0.2.0] - 2026-12-10', '## [0.0.9] - 2026-12-10'), ['0.1.0', '--check'],
    '0.1.0 comes after 0.0.9; newest version first');

  expectFail('--check fails on a bad heading',
    CHANGELOG.replace('## [0.3.0]', '## Version 0.3.0'), ['0.1.0', '--check'], 'is not "## [X.Y.Z] - YYYY-MM-DD"');

  expectFail('--check fails on an unknown subsection',
    CHANGELOG.replace('### Fixes\n\n- Second fix.', '### Changed\n\n- Second fix.'), ['0.1.0', '--check'],
    '"### Changed" is not one of ### Features, ### Fixes');

  expectFail('--check fails when Unreleased is not first',
    CHANGELOG.replace('## [Unreleased]', '## [0.4.0] - 2026-12-20\n\n- Top.\n\n## [Unreleased]'), ['0.1.0', '--check'],
    '"## [Unreleased]" must be the first section');

  expectFail('--check fails on two sections for one version',
    CHANGELOG.replace('## [0.3.0]', '## [0.2.0]'), ['0.1.0', '--check'], 'version 0.2.0 has two sections');

  expectFail('missing changelog file fails', null, ['0.1.0', '--file', path.join(TMP, 'none.md')], 'not found');

  expectFail('a version that is not X.Y.Z exits 2', CHANGELOG, ['1.0'], 'is not an X.Y.Z version', 2);

  expectFail('an unknown option exits 2', CHANGELOG, ['--nope'], 'Unknown option --nope', 2);

  const own = spawnSync(process.execPath, [SCRIPT, '--check'], {cwd: ROOT, encoding: 'utf8'});
  report(`CHANGELOG.md has a section for package.json version ${PKG.version}`,
    own.status === 0 && own.stdout.startsWith('OK'), (own.stdout || '') + (own.stderr || ''));
} finally {
  fs.rmSync(TMP, {recursive: true, force: true});
}

console.log(failures ? `\n${failures} test(s) failed` : '\nall tests passed');
process.exit(failures ? 1 : 0);
