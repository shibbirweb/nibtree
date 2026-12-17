#!/usr/bin/env node
// Checks the context budget of the skill: what loads in every session (the description),
// what loads when the skill is used (SKILL.md) and what one role reads (one reference file).
// Usage: node tests/budget.test.js
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..');
const REFERENCES = path.join(ROOT, 'references');
const MAX_DESCRIPTION_CHARS = 400;
const MAX_SKILL_LINES = 100;
const MAX_REFERENCE_LINES = 200;
const MAX_ADDITIONS_LINES = 80;

// Delivery mode lives in its own reference and its own template additions, so a plan that
// does not use it pays nothing for it: one row in SKILL.md, no word in the base files.
const DELIVERY_REFERENCE = 'references/delivery-mode.md';
const DELIVERY_ADDITIONS = ['assets/delivery-readme-additions.md', 'assets/delivery-part-additions.md'];
const BASE_FILES = [
  'assets/readme-template.md',
  'assets/part-template.md',
  'references/planning.md',
  'references/sizing.md',
  'references/running-a-part.md',
  'references/advisor.md',
  'references/changing-a-plan.md',
];

let failures = 0;

function report(name, ok, detail) {
  console.log(`${ok ? 'pass' : 'FAIL'}  ${name}${detail ? ` (${detail})` : ''}`);
  if (!ok) {
    failures++;
  }
}

function read(file) {
  return fs.readFileSync(path.join(ROOT, file), 'utf8');
}

function lineCount(text) {
  return text.split('\n').length - (text.endsWith('\n') ? 1 : 0);
}

// A rough token count: about four characters per token for English prose.
function tokens(text) {
  return Math.round(text.length / 4);
}

const skill = read('SKILL.md');
const frontmatter = /^---\n([\s\S]*?)\n---\n/.exec(skill);
const description = frontmatter ? (/^description: (.*)$/m.exec(frontmatter[1]) || [])[1] : undefined;

report('SKILL.md has a description in its frontmatter', Boolean(description));
if (description) {
  report(`description is at most ${MAX_DESCRIPTION_CHARS} characters`,
    description.length <= MAX_DESCRIPTION_CHARS,
    `${description.length} characters, about ${tokens(description)} tokens`);
}

report(`SKILL.md is at most ${MAX_SKILL_LINES} lines`,
  lineCount(skill) <= MAX_SKILL_LINES,
  `${lineCount(skill)} lines, about ${tokens(skill)} tokens`);

const referenceFiles = fs.readdirSync(REFERENCES).filter(f => f.endsWith('.md')).sort();
referenceFiles.forEach(file => {
  const text = read(path.join('references', file));
  report(`references/${file} is at most ${MAX_REFERENCE_LINES} lines`,
    lineCount(text) <= MAX_REFERENCE_LINES,
    `${lineCount(text)} lines, about ${tokens(text)} tokens`);
});

const linked = [...new Set((skill.match(/references\/[\w.-]+\.md/g) || []))];
report('SKILL.md links at least one reference', linked.length > 0, `${linked.length} linked`);
linked.forEach(link => {
  report(`${link} linked from SKILL.md exists`, fs.existsSync(path.join(ROOT, link)));
});

// A reference not linked from SKILL.md must be linked from a reference that is, so an agent
// that starts from SKILL.md can reach every file.
const reachable = new Set(linked.map(link => path.basename(link)));
linked.forEach(link => {
  if (!fs.existsSync(path.join(ROOT, link))) {
    return;
  }
  referenceFiles.forEach(file => {
    if (read(link).includes(file)) {
      reachable.add(file);
    }
  });
});
referenceFiles.forEach(file => {
  report(`references/${file} is reachable from SKILL.md`, reachable.has(file));
});

report(`${DELIVERY_REFERENCE} exists`, fs.existsSync(path.join(ROOT, DELIVERY_REFERENCE)));

const deliveryLines = skill.split('\n').filter(line => /delivery/i.test(line));
report('SKILL.md mentions delivery mode on one line only (its row in the role table)',
  deliveryLines.length === 1 && deliveryLines[0].startsWith('|') && deliveryLines[0].includes(DELIVERY_REFERENCE),
  `${deliveryLines.length} line(s)`);

BASE_FILES.forEach(file => {
  report(`${file} does not mention delivery mode`, !/delivery/i.test(read(file)));
});

DELIVERY_ADDITIONS.forEach(file => {
  const exists = fs.existsSync(path.join(ROOT, file));
  report(`${file} exists`, exists);
  if (exists) {
    const text = read(file);
    report(`${file} is at most ${MAX_ADDITIONS_LINES} lines`,
      lineCount(text) <= MAX_ADDITIONS_LINES,
      `${lineCount(text)} lines, about ${tokens(text)} tokens`);
    report(`${file} is named in ${DELIVERY_REFERENCE}`, read(DELIVERY_REFERENCE).includes(file));
  }
});

console.log(failures ? `\n${failures} test(s) failed` : '\nall tests passed');
process.exit(failures ? 1 : 0);
