#!/usr/bin/env node
// Builds the API container image and, for `smoke`, starts it against the local
// Supabase stack, probes health and the anonymous boundary, then stops it.
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const action = process.argv[2] ?? 'build';
const image = process.env.API_IMAGE ?? 'daily-gallery-api:local';
const container = `daily-gallery-api-smoke-${process.pid}`;

function run(command, args, options = {}) {
  return execFileSync(command, args, { stdio: 'inherit', cwd: root, ...options });
}

function readEnvFile() {
  const path = join(root, '.env');
  const values = {};
  if (!existsSync(path)) return values;
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const match = /^([A-Z0-9_]+)=(.*)$/.exec(line.trim());
    if (match) values[match[1]] = match[2];
  }
  return values;
}

function build() {
  run('docker', ['build', '--platform', 'linux/arm64', '-t', image, 'apps/api']);
  const digest = execFileSync('docker', ['image', 'inspect', '--format', '{{index .RepoDigests 0}}', image], {
    cwd: root,
    encoding: 'utf8',
  }).trim();
  console.log(`Built ${image}`);
  console.log(`Repo digest: ${digest || 'not pushed (local image only)'}`);
}

function smoke() {
  const env = readEnvFile();
  const required = ['DATABASE_URL', 'SUPABASE_URL', 'SUPABASE_SERVICE_ROLE_KEY', 'JWT_SECRET', 'INVITE_SECRET_KEY', 'MAPTILER_KEY'];
  const missing = required.filter((key) => !env[key]);
  if (missing.length > 0) {
    console.error(`Missing configuration in .env: ${missing.join(', ')}`);
    process.exit(1);
  }
  // Inside the container, the loopback services of the host are reachable via
  // host.docker.internal; nothing is rewritten in the repository .env.
  const rewrite = (value) => value.replaceAll('127.0.0.1', 'host.docker.internal').replaceAll('localhost', 'host.docker.internal');
  const args = [
    'run', '--rm', '-d', '--name', container, '-p', '18080:8080',
    '-e', 'ENV=local',
    '-e', 'WORKER_ENABLED=false',
    '-e', `API_PUBLIC_BASE_URL=http://127.0.0.1:18080`,
    '-e', `DATABASE_URL=${rewrite(env.DATABASE_URL)}`,
    '-e', `SUPABASE_URL=${rewrite(env.SUPABASE_URL)}`,
    '-e', `SUPABASE_INTERNAL_URL=${rewrite(env.SUPABASE_URL)}`,
    '-e', `SUPABASE_ANON_KEY=${env.SUPABASE_ANON_KEY ?? ''}`,
    '-e', `SUPABASE_SERVICE_ROLE_KEY=${env.SUPABASE_SERVICE_ROLE_KEY}`,
    '-e', `JWT_SECRET=${env.JWT_SECRET}`,
    '-e', `INVITE_SECRET_KEY=${env.INVITE_SECRET_KEY}`,
    '-e', `MAPTILER_KEY=${env.MAPTILER_KEY}`,
    '-e', `INVITE_LINK_BASE_URL=${env.INVITE_LINK_BASE_URL ?? 'https://invites.invalid'}`,
    image,
  ];
  run('docker', args);
  const cleanup = () => spawnSync('docker', ['rm', '-f', container], { stdio: 'ignore' });
  process.on('exit', cleanup);

  const deadline = Date.now() + 60_000;
  const probe = (path, expected) => {
    const result = spawnSync('curl', ['-s', '-o', '/dev/null', '-w', '%{http_code}', `http://127.0.0.1:18080${path}`], { encoding: 'utf8' });
    return { code: result.stdout?.trim(), ok: result.stdout?.trim() === String(expected) };
  };
  while (Date.now() < deadline) {
    const health = probe('/v1/health', 200);
    if (health.ok) break;
    spawnSync('sleep', ['1']);
  }
  const health = probe('/v1/health', 200);
  if (!health.ok) {
    const logs = spawnSync('docker', ['logs', '--tail', '40', container], { encoding: 'utf8' });
    console.error(`Health probe failed (status ${health.code})`);
    console.error(logs.stdout ?? '');
    process.exit(1);
  }
  const unauthorized = probe('/v1/me/bootstrap', 401);
  if (!unauthorized.ok) {
    console.error(`Expected 401 from /v1/me/bootstrap, got ${unauthorized.code}`);
    process.exit(1);
  }
  console.log(`Container smoke OK: ${image} answered /v1/health and rejected anonymous bootstrap.`);
  cleanup();
}

if (action === 'build') build();
else if (action === 'smoke') smoke();
else {
  console.error(`Unknown action: ${action}`);
  process.exit(1);
}
