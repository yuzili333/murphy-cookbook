import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, statSync, writeFileSync, existsSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const generator = fileURLToPath(new URL('runtime-env.mjs', import.meta.url));
const fields = { SILICONFLOW_API_KEY: 'fixture-key', SILICONFLOW_QWEN_MODEL: 'fixture/model' };

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), 'murphy-env-'));
  t.after(() => rmSync(dir, { recursive: true }));
  const file = join(dir, 'server.env');
  function run(env, ...args) {
    const result = spawnSync(process.execPath, [generator, file, ...args], { env, encoding: 'utf8' });
    assert.doesNotMatch(result.stdout + result.stderr, /fixture-key|fixture\/model/);
    return result.status;
  }
  return { dir, file, run };
}

test('local and CI inputs produce the same private two-field configuration', (t) => {
  const expected = 'SILICONFLOW_API_KEY=fixture-key\nSILICONFLOW_QWEN_MODEL=fixture/model\n';
  const ci = fixture(t);
  assert.equal(ci.run({ ...fields, EXTRA: 'other' }), 0);
  assert.equal(statSync(ci.file).mode & 0o777, 0o600);
  assert.equal(readFileSync(ci.file, 'utf8'), expected);
  const local = fixture(t);
  const source = join(local.dir, '.env');
  writeFileSync(source, expected + 'EXTRA=other\n');
  assert.equal(local.run({}, source), 0);
  assert.equal(readFileSync(local.file, 'utf8'), expected);
});

test('reject missing values, injected lines and replacement of an existing file', (t) => {
  const { file, run } = fixture(t);
  for (const key of Object.keys(fields)) {
    assert.notEqual(run({ ...fields, [key]: '' }), 0);
    assert.notEqual(run({ ...fields, [key]: 'bad\nINJECTED=1' }), 0);
  }
  assert.equal(existsSync(file), false);
  writeFileSync(file, 'existing');
  assert.notEqual(run(fields), 0);
  assert.equal(readFileSync(file, 'utf8'), 'existing');
});
