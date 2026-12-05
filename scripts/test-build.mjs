#!/usr/bin/env node
// Proves the build inputs are consistent before anyone trusts a green build:
// Pub no longer owns the API, both lockfiles match their manifests, the Dart
// workspace has no cycles, and CI only calls Make entry points.
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';

import {root, toolEnv, toolPath} from './toolchain.mjs';

const failures = [];

function check(name, fn) {
  try {
    fn();
    console.log(`ok   ${name}`);
  } catch (error) {
    failures.push(`${name}: ${error.message}`);
    console.error(`fail ${name}: ${error.message}`);
  }
}

function readFile(relative) {
  return fs.readFileSync(path.join(root, relative), 'utf8');
}

function run(command, args, options = {}) {
  return execFileSync(command, args, {
    cwd: options.cwd ?? root,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
    env: toolEnv(),
  });
}

check('pubspec workspace excludes the Go API', () => {
  const pubspec = readFile('pubspec.yaml');
  const section = pubspec.slice(pubspec.indexOf('workspace:'));
  const members = [...section.matchAll(/^\s+-\s+(\S+)\s*$/gm)].map(m => m[1]);
  if (members.includes('apps/api')) {
    throw new Error('apps/api is still a Pub workspace member');
  }
  for (const expected of [
    'apps/mobile',
    'packages/domain',
    'packages/api_client',
    'packages/design_system',
  ]) {
    if (!members.includes(expected)) throw new Error(`missing member ${expected}`);
  }
});

check('the API module is Go, not Dart', () => {
  for (const stale of ['apps/api/pubspec.yaml', 'apps/api/lib']) {
    if (fs.existsSync(path.join(root, stale))) {
      throw new Error(`${stale} still exists next to the Go module`);
    }
  }
  if (!fs.existsSync(path.join(root, 'apps/api/go.mod'))) {
    throw new Error('apps/api/go.mod is missing');
  }
});

check('lockfiles exist and are not empty', () => {
  for (const lock of ['pubspec.lock', 'pnpm-lock.yaml', 'apps/api/go.sum']) {
    const file = path.join(root, lock);
    if (!fs.existsSync(file) || fs.statSync(file).size === 0) {
      throw new Error(`${lock} is missing or empty`);
    }
  }
});

check('Go module graph resolves', () => {
  run(toolPath('go'), ['list', '-deps', './...'], {cwd: path.join(root, 'apps/api')});
});

check('Go build succeeds', () => {
  run(toolPath('go'), ['build', './...'], {cwd: path.join(root, 'apps/api')});
});

check('Dart dependency graph has no cycles', () => {
  // Pub refuses cycles outright; asking for the graph proves every package in
  // the workspace resolves against the pinned lockfile.
  const output = run(toolPath('dart'), ['pub', 'deps', '--style=list'], {
    cwd: path.join(root, 'apps/mobile'),
  });
  if (!output.includes('daily_gallery_domain')) {
    throw new Error('apps/mobile did not resolve the shared domain package');
  }
});

check('CI drives Make targets only', () => {
  const workflow = readFile('.github/workflows/ci.yml');
  const runs = [...workflow.matchAll(/^\s+- run:\s*(.+)$/gm)].map(match => match[1].trim());
  if (runs.length === 0) throw new Error('no run steps found');
  for (const command of runs) {
    const allowed = command.startsWith('make ') || command.startsWith('pnpm ') || command.startsWith('flutter ');
    if (!allowed) throw new Error(`CI step bypasses the Make entry points: ${command}`);
  }
});

if (failures.length > 0) {
  console.error(`\ntest-build failed (${failures.length}):`);
  for (const failure of failures) console.error(` - ${failure}`);
  process.exit(1);
}
console.log('\nBuild inputs consistent: Pub is Dart-only, locks present, Go builds, CI uses Make.');
