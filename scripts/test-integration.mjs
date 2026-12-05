#!/usr/bin/env node
// Runs the suites that need a live PostgreSQL/Supabase stack. It fails loudly
// when DATABASE_URL is missing instead of silently skipping the contracts.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { goDir, root, toolEnv, toolPath } from './toolchain.mjs';

const pkg = process.argv.find((arg) => arg.startsWith('--package='));
const scope = pkg ? pkg.slice('--package='.length) : 'api';

function envFromFile() {
  const path = join(root, '.env');
  const values = {};
  if (!existsSync(path)) return values;
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const match = /^([A-Z0-9_]+)=(.*)$/.exec(line.trim());
    if (match) values[match[1]] = match[2];
  }
  return values;
}

const env = { ...toolEnv(), ...envFromFile(), ...process.env };
// The API process reaches Auth over loopback even when .env names the LAN
// address a phone would use; without this the suites hang on an unreachable host.
env.SUPABASE_INTERNAL_URL ??= 'http://127.0.0.1:54321';
if (!env.DATABASE_URL) {
  console.error('DATABASE_URL is required for integration tests (see README "Local stack").');
  process.exit(1);
}

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, env, stdio: 'inherit' });
  if (result.status !== 0) {
    console.error(`failed: ${command} ${args.join(' ')}`);
    process.exit(result.status ?? 1);
  }
}

if (scope === 'api') {
  // Migrations first: the suites assume the versioned schema is applied.
  run(toolPath('go'), ['run', './cmd/migrate'], goDir);
  run(toolPath('go'), ['test', './internal/...'], goDir);
  run(toolPath('go'), ['test', './test/...', '-count=1'], goDir);
} else {
  console.error(`unknown integration package: ${scope}`);
  process.exit(1);
}
