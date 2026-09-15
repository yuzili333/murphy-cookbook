import assert from 'node:assert/strict';
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { validateHarness } from './harness-check.mjs';

const repositoryRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const fixtureFiles = [
  'AGENTS.md',
  '.agents/skills/murphy-development/SKILL.md',
  'docs/harness/architecture.md',
  'docs/harness/verification.md',
  'docs/harness/task-record.md',
  'docs/harness/validation.json',
  'package.json',
];

function withFixture(run) {
  const root = mkdtempSync(join(tmpdir(), 'murphy-harness-check-'));
  try {
    for (const file of fixtureFiles) {
      cpSync(join(repositoryRoot, file), join(root, file), { recursive: true });
    }
    run(root);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
}

function edit(root, file, change) {
  const path = join(root, file);
  writeFileSync(path, change(readFileSync(path, 'utf8')));
}

test('valid repository Harness passes', () => {
  assert.deepEqual(validateHarness(repositoryRoot), []);
});

test('a missing guidance link is reported', () => withFixture((root) => {
  edit(root, 'AGENTS.md', (content) => `${content}\n[missing](docs/harness/absent.md)\n`);
  assert.ok(validateHarness(root).some((error) => error.includes('missing local link target')));
}));

test('wrong skill metadata is reported', () => withFixture((root) => {
  edit(root, '.agents/skills/murphy-development/SKILL.md', (content) =>
    content.replace('name: murphy-development', 'name: unrelated-skill'));
  assert.ok(validateHarness(root).some((error) => error.includes('Skill name must be murphy-development')));
}));

test('a validation command removed from package scripts is reported', () => withFixture((root) => {
  edit(root, 'package.json', (content) => {
    const packageData = JSON.parse(content);
    delete packageData.scripts['build:server'];
    return JSON.stringify(packageData);
  });
  assert.ok(validateHarness(root).some((error) => error.includes('server references missing script build:server')));
}));
