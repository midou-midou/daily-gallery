#!/usr/bin/env node
// Bootstraps dependencies without ever installing or upgrading SDKs silently.
import {execFileSync} from 'node:child_process';
import {existsSync} from 'node:fs';
import path from 'node:path';

import {goDir, root, toolEnv, toolPath} from './toolchain.mjs';

const run = (cmd, args, cwd = root) => {
  console.log(`\n$ ${cmd} ${args.join(' ')}`);
  execFileSync(cmd, args, {cwd, stdio: 'inherit', env: toolEnv()});
};

run(process.execPath, ['scripts/check-tools.mjs']);

const hasPnpmLock = existsSync(path.join(root, 'pnpm-lock.yaml'));
const installArgs = ['install', ...(hasPnpmLock ? ['--frozen-lockfile'] : [])];
// Reuse the pnpm entry point with the Node version that passed check-tools.
const pnpmPath = process.env.npm_config_user_agent?.startsWith('pnpm/')
  ? process.env.npm_execpath
  : undefined;
if (pnpmPath) {
  run(process.execPath, [pnpmPath, ...installArgs]);
} else {
  run('pnpm', installArgs);
}
if (!hasPnpmLock) {
  console.log('Note: pnpm-lock.yaml was created by this run; review and commit it.');
}

// Go module cache lives inside the workspace so the sandbox never needs $HOME.
run('go', ['mod', 'download'], goDir);

const hasPubLock = existsSync(path.join(root, 'pubspec.lock'));
run(toolPath('flutter'), ['pub', 'get', ...(hasPubLock ? ['--enforce-lockfile'] : [])]);
if (!hasPubLock) {
  console.log('Note: pubspec.lock was created by this run; review and commit it.');
}
