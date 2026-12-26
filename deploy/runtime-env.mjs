import { readFileSync, writeFileSync } from 'node:fs';
import { parseEnv } from 'node:util';

// Local release: pass the project .env as the second argument. CI injects
// only the two production secrets into the publishing step.
const [, , destination, source] = process.argv;
if (!destination) throw new Error('Expected a new server.env path');
const env = source ? parseEnv(readFileSync(source, 'utf8')) : process.env;
const lines = ['SILICONFLOW_API_KEY', 'SILICONFLOW_QWEN_MODEL'].map((key) => {
  const value = env[key];
  if (!value || !/^[a-zA-Z0-9._:+/=~-]+$/.test(value)) {
    throw new Error(`Missing or invalid ${key}`);
  }
  return `${key}=${value}\n`;
});
writeFileSync(destination, lines.join(''), { flag: 'wx', mode: 0o600 });
