#!/usr/bin/env node
// Local Supabase lifecycle. Destructive reset requires an explicit ENV=local.
import {execFileSync} from 'node:child_process';
import path from 'node:path';
import process from 'node:process';

const root = path.resolve(new URL('..', import.meta.url).pathname);
const action = process.argv[2];
const envName = process.env.ENV ?? 'local';

const known = new Set(['up', 'down', 'reset', 'gateway-check', 'gateway-up', 'gateway-down']);
if (!known.has(action)) {
  console.error('usage: node scripts/services.mjs <up|down|reset|gateway-check|gateway-up|gateway-down>');
  process.exit(2);
}

if (envName !== 'local') {
  console.error(`services ${action} refused: ENV=${envName}. Local services are never managed against hosted projects.`);
  process.exit(1);
}

const composeFile = path.join(root, 'deploy/auth-gateway/compose.yaml');

// Docker Desktop ships the Compose v2 plugin as `docker compose`; minimal
// installs only have the standalone v1 binary. Use whichever is present so the
// validation is not a false failure on a working host.
function composeCommand() {
  try {
    execFileSync('docker', ['compose', 'version'], {stdio: 'ignore'});
    return ['docker', ['compose']];
  } catch {
    return ['docker-compose', []];
  }
}

function compose(args) {
  const [binary, prefix] = composeCommand();
  console.log(`$ ${binary} ${prefix.join(' ')} -f deploy/auth-gateway/compose.yaml ${args.join(' ')}`.replace(/ +/g, ' '));
  execFileSync(binary, [...prefix, '-f', composeFile, ...args], {
    cwd: root,
    stdio: 'inherit',
    env: {...process.env, ENV: 'local'},
  });
}

if (action.startsWith('gateway-')) {
  // The self-hosted Auth topology is a deployment artifact: validate it here,
  // and only start it when someone asks for that explicitly.
  if (action === 'gateway-check') {
    compose(['config', '--quiet']);
    console.log('auth-gateway compose file is structurally valid (no containers started)');
    process.exit(0);
  }
  if (action === 'gateway-up') {
    compose(['up', '-d', '--build']);
    process.exit(0);
  }
  compose(['down', '--remove-orphans']);
  process.exit(0);
}

let supabase;
try {
  supabase = execFileSync('pnpm', ['exec', 'supabase', '--version'], {cwd: root, encoding: 'utf8'}).trim();
  console.log(`supabase CLI: ${supabase}`);
} catch {
  console.error('Supabase CLI not installed. Add the pinned CLI once with: pnpm add -D -w supabase@<pinned-version>');
  process.exit(1);
}

const commands = {
  up: ['start', ...(process.env.SUPABASE_START_ARGS?.trim().split(/\s+/) ?? [])],
  down: ['stop'],
  reset: ['db', 'reset', '--local'],
};
console.log(`$ supabase ${commands[action].join(' ')}`);
execFileSync('pnpm', ['exec', 'supabase', ...commands[action]], {cwd: root, stdio: 'inherit', env: {...process.env, ENV: 'local'}});
