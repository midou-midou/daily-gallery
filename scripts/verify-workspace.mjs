#!/usr/bin/env node
// Structural checks that do not need a device: the Pub workspace must not
// contain the Go API, lockfiles must exist, and the Go module must build.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { goDir, root, toolEnv, toolPath } from './toolchain.mjs';

const failures = [];

const pubspec = readFileSync(join(root, 'pubspec.yaml'), 'utf8');
const members = [...pubspec.matchAll(/^\s+-\s+(\S+)\s*$/gm)].map((match) => match[1]);
if (members.includes('apps/api')) failures.push('pubspec.yaml still lists apps/api as a Dart workspace member');
for (const member of ['apps/mobile', 'packages/domain', 'packages/api_client', 'packages/design_system']) {
  if (!members.includes(member)) failures.push(`pubspec.yaml is missing workspace member ${member}`);
}
for (const file of ['pubspec.lock', 'pnpm-lock.yaml', 'apps/api/go.mod', 'apps/api/go.sum']) {
  if (!existsSync(join(root, file))) failures.push(`missing ${file}`);
}
if (existsSync(join(root, 'apps/api/pubspec.yaml'))) failures.push('apps/api/pubspec.yaml should be gone after the Go migration');
if (existsSync(join(root, 'apps/api/lib'))) failures.push('apps/api/lib (Dart backend) should be gone after the Go migration');

const build = spawnSync(toolPath('go'), ['build', './...'], { cwd: goDir, env: toolEnv(), encoding: 'utf8' });
if (build.status !== 0) failures.push(`go build failed:\n${build.stderr ?? ''}`);

if (failures.length > 0) {
  for (const failure of failures) console.error(`- ${failure}`);
  process.exit(1);
}
console.log('Workspace structure OK: Go API outside Pub, lockfiles present, Go build clean.');
