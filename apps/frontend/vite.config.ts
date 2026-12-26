import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

const frontendRoot = dirname(fileURLToPath(import.meta.url));
const workspaceRoot = resolve(frontendRoot, '../..');
const certDir = resolve(workspaceRoot, '.local', 'certs');
const certFile = resolve(certDir, 'frontend-dev-cert.pem');
const keyFile = resolve(certDir, 'frontend-dev-key.pem');

function resolveHttpsConfig() {
  if (!existsSync(certFile) || !existsSync(keyFile)) {
    return undefined;
  }

  return {
    cert: readFileSync(certFile),
    key: readFileSync(keyFile),
  };
}

const httpsConfig = resolveHttpsConfig();

export default defineConfig(({ command, isPreview }) => ({
  base: command === 'build' || isPreview ? '/murphy/' : '/',
  root: frontendRoot,
  envDir: workspaceRoot,
  plugins: [
    react(),
    {
      name: 'murphy-offline-cookbook',
      apply: 'build',
      enforce: 'post',
      generateBundle(_, bundle) {
        const files = Object.keys(bundle)
          .filter((name) => name.startsWith('assets/') && !name.endsWith('.map'))
          .sort();
        const hash = createHash('sha256');
        const brand = resolve(frontendRoot, 'public/brand');
        if (existsSync(brand))
          for (const name of readdirSync(brand).sort()) {
            if (!/\.(png|svg|webp)$/.test(name)) continue;
            files.push('brand/' + name);
            hash.update(readFileSync(resolve(brand, name)));
          }
        const version = hash.update(JSON.stringify(files)).digest('hex').slice(0, 16);
        const worker = readFileSync(resolve(frontendRoot, 'offline-worker.js'), 'utf8');
        this.emitFile({
          type: 'asset',
          fileName: 'sw.js',
          source:
            'const version=' +
            JSON.stringify(version) +
            '; const files=' +
            JSON.stringify(files) +
            ';\n' +
            worker,
        });
      },
    },
  ],
  server: {
    host: '0.0.0.0',
    // https: httpsConfig,
    port: 5173,
    proxy: {
      '/api': {
        target: process.env.VITE_DEV_API_PROXY_TARGET ?? 'http://localhost:3001',
        changeOrigin: true,
      },
    },
  },
  preview: {
    host: '0.0.0.0',
    https: process.env.MURPHY_E2E ? undefined : httpsConfig,
    port: 4173,
    proxy: process.env.MURPHY_E2E
      ? {
          '/murphy/api': {
            target: process.env.VITE_DEV_API_PROXY_TARGET ?? 'http://127.0.0.1:3001',
            rewrite: (path) => path.replace(/^\/murphy/, ''),
          },
        }
      : undefined,
  },
}));
