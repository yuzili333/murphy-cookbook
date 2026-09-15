import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const requiredFiles = [
  'AGENTS.md',
  '.agents/skills/murphy-development/SKILL.md',
  'docs/harness/architecture.md',
  'docs/harness/verification.md',
  'docs/harness/task-record.md',
  'docs/harness/validation.json',
];

function readRequired(root, file, errors) {
  const absolutePath = join(root, file);
  if (!existsSync(absolutePath)) {
    errors.push(`Missing required file: ${file}`);
    return null;
  }
  try {
    return readFileSync(absolutePath, 'utf8');
  } catch (error) {
    errors.push(`Cannot read ${file}: ${error.message}`);
    return null;
  }
}

function checkMarkdownLinks(root, file, content, errors) {
  const linkPattern = /\[[^\]]+\]\(([^)]+)\)/g;
  for (const match of content.matchAll(linkPattern)) {
    const target = match[1].trim().split('#', 1)[0];
    if (!target || /^(?:[a-z][a-z\d+.-]*:|\/\/)/i.test(target)) continue;

    const absoluteTarget = resolve(root, dirname(file), target);
    const relativeTarget = relative(root, absoluteTarget);
    if (relativeTarget === '..' || relativeTarget.startsWith(`..${sep}`)) {
      errors.push(`${file}: link escapes repository: ${target}`);
    } else if (!existsSync(absoluteTarget)) {
      errors.push(`${file}: missing local link target: ${target}`);
    }
  }
}

function checkSkill(content, errors) {
  const match = content.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n/);
  if (!match) {
    errors.push('Skill has no valid YAML frontmatter');
    return;
  }

  const fields = Object.fromEntries(
    match[1].split(/\r?\n/)
      .map((line) => line.match(/^([a-z][a-z\d_-]*):\s*(.+)$/))
      .filter(Boolean)
      .map((parts) => [parts[1], parts[2].trim()]),
  );
  if (fields.name !== 'murphy-development') {
    errors.push('Skill name must be murphy-development');
  }
  if (!fields.description || /^(?:TODO|placeholder)/i.test(fields.description)) {
    errors.push('Skill description must be substantive');
  }
}

function parseJson(content, file, errors) {
  if (content === null) return null;
  try {
    return JSON.parse(content);
  } catch (error) {
    errors.push(`Invalid JSON in ${file}: ${error.message}`);
    return null;
  }
}

function checkCommands(packageData, validation, errors) {
  const scripts = packageData?.scripts;
  if (!scripts || typeof scripts !== 'object') {
    errors.push('package.json has no scripts object');
    return;
  }

  for (const name of ['harness:check', 'harness:verify']) {
    if (typeof scripts[name] !== 'string' || !scripts[name].trim()) {
      errors.push(`Missing root script: ${name}`);
    }
  }

  const verificationSteps = String(scripts['harness:verify'] ?? '')
    .split('&&')
    .map((step) => step.trim());
  if (verificationSteps.join('|') !== [
    'pnpm harness:check',
    'pnpm test:api',
    'pnpm build',
  ].join('|')) {
    errors.push('harness:verify must run harness:check, test:api, then build');
  }

  if (validation?.version !== 1 || !validation.scopes || typeof validation.scopes !== 'object') {
    errors.push('validation.json must define version 1 scopes');
    return;
  }

  for (const scope of ['server', 'frontend']) {
    const entry = validation.scopes[scope];
    if (!entry || !Array.isArray(entry.requiredScripts) || entry.requiredScripts.length === 0) {
      errors.push(`validation.json: ${scope} needs requiredScripts`);
      continue;
    }
    if (entry.optionalScripts !== undefined && !Array.isArray(entry.optionalScripts)) {
      errors.push(`validation.json: ${scope} optionalScripts must be an array`);
      continue;
    }
    for (const name of [...entry.requiredScripts, ...(entry.optionalScripts ?? [])]) {
      if (typeof name !== 'string' || typeof scripts[name] !== 'string') {
        errors.push(`validation.json: ${scope} references missing script ${String(name)}`);
      }
    }
  }
  if (validation.scopes.ios?.manual !== true) {
    errors.push('validation.json: ios must be marked manual');
  }
}

export function validateHarness(root) {
  const errors = [];
  const contents = Object.fromEntries(
    requiredFiles.map((file) => [file, readRequired(root, file, errors)]),
  );

  for (const file of requiredFiles.filter((name) => name.endsWith('.md'))) {
    if (contents[file] !== null) checkMarkdownLinks(root, file, contents[file], errors);
  }
  if (contents['.agents/skills/murphy-development/SKILL.md'] !== null) {
    checkSkill(contents['.agents/skills/murphy-development/SKILL.md'], errors);
  }

  const packageData = parseJson(readRequired(root, 'package.json', errors), 'package.json', errors);
  const validation = parseJson(contents['docs/harness/validation.json'], 'validation.json', errors);
  checkCommands(packageData, validation, errors);
  return errors;
}

const thisFile = fileURLToPath(import.meta.url);
if (process.argv[1] && resolve(process.argv[1]) === thisFile) {
  const root = resolve(dirname(thisFile), '..');
  const errors = validateHarness(root);
  if (errors.length > 0) {
    for (const error of errors) process.stderr.write(`Harness check: ${error}\n`);
    process.exitCode = 1;
  } else {
    process.stdout.write('Harness check passed: guidance, skill, links, and command map are consistent.\n');
  }
}
