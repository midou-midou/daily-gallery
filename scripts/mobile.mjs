#!/usr/bin/env node
// Wraps `flutter <args>` and forwards local `.env` configuration as
// `--dart-define` values. The anon key is public, but keeping it in `.env`
// avoids committing deployment values to source control.
import {existsSync, readFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import path from 'node:path';
import process from 'node:process';

const root = path.resolve(new URL('..', import.meta.url).pathname);
const forward = ['SUPABASE_URL', 'SUPABASE_ANON_KEY', 'API_BASE_URL', 'MAPTILER_KEY', 'INVITE_LINK_BASE_URL'];

const env = {...process.env};
const envFile = path.join(root, '.env');
if (existsSync(envFile)) {
  for (const raw of readFileSync(envFile, 'utf8').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    const value = line.slice(eq + 1).trim().replace(/^"(.*)"$/, '$1');
    if (env[key] === undefined) env[key] = value;
  }
}

const defines = forward.filter((key) => env[key]).map((key) => `--dart-define=${key}=${env[key]}`);
const args = [...process.argv.slice(2), ...defines];
const result = spawnSync('flutter', args, {cwd: path.join(root, 'apps/mobile'), stdio: 'inherit', env});
process.exit(result.status ?? 1);
