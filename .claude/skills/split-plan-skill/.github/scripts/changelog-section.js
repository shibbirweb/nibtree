#!/usr/bin/env node
// Prints one version's section of CHANGELOG.md, or checks the changelog format.
// Usage: node .github/scripts/changelog-section.js [version] [--check] [--file <path>]
//   version         defaults to the version in package.json
//   --check         check the whole file format and that the version has a non-empty section;
//                   prints OK instead of the section
//   --file <path>   changelog to read (default: CHANGELOG.md at the repository root)
// Exit codes: 0 found (or OK), 1 the section is missing or empty or the format is wrong, 2 usage error.
// The release workflow writes the printed section to a file and uses it as the GitHub release description.
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..', '..');
const VERSION_HEADING = /^## \[?(\d+\.\d+\.\d+)\]?(?: - (\d{4}-\d{2}-\d{2}))?\s*$/;
const UNRELEASED_HEADING = /^## \[?Unreleased\]?\s*$/i;
const SUBSECTIONS = ['### Features', '### Fixes'];
const LINK_DEFINITION = /^\[[^\]]+\]: \S/;

function usage(message) {
  console.error(message);
  console.error('Usage: node .github/scripts/changelog-section.js [version] [--check] [--file <path>]');
  process.exit(2);
}

function parseArgs(argv) {
  const args = {check: false, file: path.join(ROOT, 'CHANGELOG.md'), version: null};
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--check') {
      args.check = true;
    } else if (arg === '--file') {
      if (!argv[i + 1]) {
        usage('--file needs a path');
      }
      args.file = path.resolve(argv[++i]);
    } else if (arg.startsWith('-')) {
      usage(`Unknown option ${arg}`);
    } else if (args.version) {
      usage('Give one version only');
    } else {
      args.version = arg.replace(/^v/, '');
    }
  }
  if (!args.version) {
    args.version = JSON.parse(fs.readFileSync(path.join(ROOT, 'package.json'), 'utf8')).version;
  }
  if (!/^\d+\.\d+\.\d+$/.test(args.version)) {
    usage(`"${args.version}" is not an X.Y.Z version`);
  }
  return args;
}

// Splits the file into its `## ` sections. Lines inside fenced code blocks are never headings,
// and link definitions at the end of the file belong to no section.
function sections(text) {
  const found = [];
  let current = null;
  let inFence = false;
  text.split(/\r?\n/).forEach((line, index) => {
    if (/^\s*(```|~~~)/.test(line)) {
      inFence = !inFence;
    }
    if (!inFence && line.startsWith('## ')) {
      current = {heading: line, lineNumber: index + 1, lines: []};
      found.push(current);
      return;
    }
    if (!inFence && LINK_DEFINITION.test(line)) {
      current = null;
      return;
    }
    if (current) {
      current.lines.push(line);
    }
  });
  return found;
}

// The section body without blank lines at either end.
function body(section) {
  const lines = section.lines.slice();
  while (lines.length && !lines[0].trim()) {
    lines.shift();
  }
  while (lines.length && !lines[lines.length - 1].trim()) {
    lines.pop();
  }
  return lines.join('\n');
}

// True when the section has nothing but blank lines and subsection headings.
function isEmpty(section) {
  return !section.lines.some(line => line.trim() && !line.startsWith('### '));
}

function compareVersions(a, b) {
  const pa = a.split('.').map(Number);
  const pb = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) {
    if (pa[i] !== pb[i]) {
      return pa[i] - pb[i];
    }
  }
  return 0;
}

function checkFormat(all, file) {
  const problems = [];
  const name = path.basename(file);
  const seen = new Set();
  let previous = null;
  all.forEach((section, index) => {
    const where = `${name}: line ${section.lineNumber}`;
    if (UNRELEASED_HEADING.test(section.heading)) {
      if (index !== 0) {
        problems.push(`${where}: "## [Unreleased]" must be the first section`);
      }
    } else {
      const match = section.heading.match(VERSION_HEADING);
      if (!match) {
        problems.push(`${where}: "${section.heading}" is not "## [X.Y.Z] - YYYY-MM-DD" or "## [Unreleased]"`);
        return;
      }
      const version = match[1];
      if (seen.has(version)) {
        problems.push(`${where}: version ${version} has two sections`);
      }
      seen.add(version);
      if (previous && compareVersions(version, previous) >= 0) {
        problems.push(`${where}: ${version} comes after ${previous}; newest version first`);
      }
      previous = version;
    }
    let inFence = false;
    section.lines.forEach((line, offset) => {
      if (/^\s*(```|~~~)/.test(line)) {
        inFence = !inFence;
      }
      if (!inFence && line.startsWith('### ') && !SUBSECTIONS.includes(line.trim())) {
        problems.push(`${name}: line ${section.lineNumber + offset + 1}: "${line.trim()}" is not one of ${SUBSECTIONS.join(', ')}`);
      }
    });
  });
  return problems;
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  if (!fs.existsSync(args.file)) {
    console.error(`${args.file}: not found`);
    process.exit(1);
  }
  const all = sections(fs.readFileSync(args.file, 'utf8'));
  const name = path.basename(args.file);
  const problems = args.check ? checkFormat(all, args.file) : [];
  const section = all.find(s => {
    const match = s.heading.match(VERSION_HEADING);
    return match && match[1] === args.version;
  });
  if (!section) {
    problems.push(`${name}: no "## [${args.version}] - YYYY-MM-DD" section for version ${args.version}`);
  } else if (isEmpty(section)) {
    problems.push(`${name}: line ${section.lineNumber}: the ${args.version} section is empty; add a "- " line under ### Features or ### Fixes`);
  }
  if (problems.length) {
    problems.forEach(problem => console.error(problem));
    process.exit(1);
  }
  if (args.check) {
    console.log(`OK: ${name} has a section for ${args.version}`);
    return;
  }
  process.stdout.write(body(section) + '\n');
}

main();
