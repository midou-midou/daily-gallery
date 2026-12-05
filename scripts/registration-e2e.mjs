#!/usr/bin/env node
// One command for the registration feature's real, non-production proof:
// migrate the local database, run the Go suites that talk to Auth and
// PostgreSQL, run the Flutter widget tests, then purge synthetic accounts.
// Device-only stages are reported as blocked rather than quietly skipped.
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';

import {goDir, root, toolEnv, toolPath} from './toolchain.mjs';

// The API talks to Auth over the host's own loopback. .env may still name the
// LAN address used by a phone on the same network, which the API process
// cannot reach, so default the internal URL explicitly.
const internalAuth = process.env.SUPABASE_INTERNAL_URL ?? 'http://127.0.0.1:54321';

const failures = [];
const blocked = [];

function step(name, command, args, cwd = root) {
  process.stdout.write(`\n=== ${name} ===\n`);
  try {
    execFileSync(command, args, {cwd, stdio: 'inherit', env: toolEnv({SUPABASE_INTERNAL_URL: internalAuth})});
  } catch {
    failures.push(name);
  }
}

const env = toolEnv();
if (env.ENV && env.ENV !== 'local') {
  console.error(`registration-e2e refused: ENV=${env.ENV}. This flow creates synthetic accounts and only runs locally.`);
  process.exit(1);
}

if (!fs.existsSync(path.join(root, '.env'))) {
  console.error('registration-e2e needs a .env with DATABASE_URL, SUPABASE_URL and the Auth admin key.');
  process.exit(1);
}

step('migrate local database', toolPath('go'), ['run', './cmd/migrate'], goDir);
step('Go unit and integration suites', toolPath('go'), ['test', './internal/...', './test/...'], goDir);
step('Flutter registration widget tests', toolPath('flutter'), [
  'test',
  'test/auth',
  'test/screens',
], path.join(root, 'apps/mobile'));

// Synthetic cleanup: the tests remove their own rows, but an interrupted run
// can leave an address behind. Only addresses this suite generates are touched.
process.stdout.write('\n=== purge synthetic accounts ===\n');
try {
  const dsn = fs.readFileSync(path.join(root, '.env'), 'utf8')
    .split('\n')
    .find(line => line.startsWith('DATABASE_URL='))
    ?.slice('DATABASE_URL='.length)
    .trim();
  if (dsn) {
    const sql = `
      delete from registration_receipts where email_key like 'integration-%@example.com';
      delete from registration_intents where email_key like 'integration-%@example.com';
      delete from users where id not in (select user_id from memberships)
        and display_name in ('Nova 🧑‍🚀', 'First Name', 'Second Name');
    `;
    execFileSync('psql', [dsn, '-v', 'ON_ERROR_STOP=1', '-c', sql], {stdio: 'inherit', env});
    console.log('synthetic rows removed');
  } else {
    blocked.push('synthetic purge (DATABASE_URL missing from .env)');
  }
} catch (error) {
  // psql is optional in this checkout; the Go tests clean up after themselves.
  blocked.push(`synthetic purge via psql (${error.message.split('\n')[0]})`);
}

for (const stage of [
  'iOS simulator registration E2E (flutter test integration_test -d <simulator>)',
  'Android emulator registration E2E (flutter test integration_test -d <emulator>)',
]) {
  blocked.push(stage);
}

console.log('\n=== summary ===');
if (failures.length > 0) {
  console.error(`failed: ${failures.join(', ')}`);
}
if (blocked.length > 0) {
  console.log('not run here (no device attached):');
  for (const item of blocked) console.log(`  - ${item}`);
}
if (failures.length > 0) {
  process.exit(1);
}
console.log('registration e2e passed for the headless stages.');
