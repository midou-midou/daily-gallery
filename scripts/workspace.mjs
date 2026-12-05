#!/usr/bin/env node
// Ordered workspace runner. Makefile and pnpm scripts delegate here so the
// dependency graph is expressed in exactly one place.
import {execFileSync} from 'node:child_process';
import {existsSync, mkdirSync, rmSync} from 'node:fs';
import path from 'node:path';
import process from 'node:process';

import {root, toolEnv, toolPath} from './toolchain.mjs';

// Explicit dependency graph; mirrors the manifest dependencies and stays
// acyclic. The Go API is its own module and never imports the Dart packages.
const units = [
  {name: 'domain', dir: 'packages/domain', kind: 'dart', deps: []},
  {name: 'api_client', dir: 'packages/api_client', kind: 'dart', deps: ['domain']},
  {name: 'api', dir: 'apps/api', kind: 'go', deps: []},
  {name: 'design_system', dir: 'packages/design_system', kind: 'flutter', deps: ['domain']},
  {name: 'mobile', dir: 'apps/mobile', kind: 'flutter', deps: ['domain', 'api_client', 'design_system']},
];

const actions = new Set([
  'format-check',
  'analyze',
  'test',
  'test-race',
  'build',
  'clean',
  'dev-api',
  'migrate',
  'fixtures',
]);

function ordered(selected) {
  const byName = new Map(units.map((unit) => [unit.name, unit]));
  const result = [];
  const seen = new Set();
  const visit = (unit, trail) => {
    if (seen.has(unit.name)) return;
    if (trail.includes(unit.name)) {
      throw new Error(`Cycle in workspace graph: ${[...trail, unit.name].join(' -> ')}`);
    }
    for (const dep of unit.deps) visit(byName.get(dep), [...trail, unit.name]);
    seen.add(unit.name);
    result.push(unit);
  };
  for (const unit of selected) visit(unit, []);
  return result;
}

const args = process.argv.slice(2);
const action = args[0];
const pkgArg = args.find((arg) => arg.startsWith('--package='));
const packageName = pkgArg?.slice('--package='.length);

if (!action || !actions.has(action)) {
  console.error(`usage: node scripts/workspace.mjs <${[...actions].join('|')}> [--package=name]`);
  process.exit(2);
}

let selected = units;
if (packageName) {
  const unit = units.find((item) => item.name === packageName);
  if (!unit) {
    console.error(`Unknown package "${packageName}". Known: ${units.map((u) => u.name).join(', ')}`);
    process.exit(2);
  }
  selected = [unit];
}

function run(cmd, cmdArgs, cwd, extraEnv = {}) {
  console.log(`\n$ (${path.relative(root, cwd) || '.'}) ${cmd} ${cmdArgs.join(' ')}`);
  execFileSync(cmd, cmdArgs, {
    cwd,
    stdio: 'inherit',
    env: toolEnv(extraEnv),
  });
}

function unitCommand(unit, name) {
  if (unit.kind === 'go') {
    const base = {dir: unit.dir};
    switch (name) {
      case 'analyze':
        return () => run('go', ['vet', './...'], path.join(root, base.dir));
      case 'test':
        return () => run('go', ['test', './...'], path.join(root, base.dir));
      case 'test-race':
        return () => run('go', ['test', '-race', './...'], path.join(root, base.dir));
      case 'build':
        return () => {
          mkdirSync(path.join(root, 'artifacts', 'api'), {recursive: true});
          run('go', ['build', '-trimpath', '-o', '../../artifacts/api/server', './cmd/server'], path.join(root, base.dir));
        };
      case 'migrate':
        return () => run('go', ['run', './cmd/migrate', ...args.slice(1)], path.join(root, base.dir));
      default:
        return null;
    }
  }

  const isFlutter = unit.kind === 'flutter';
  switch (name) {
    case 'format-check':
      return () => run(toolPath('dart'), ['format', '--output=none', '--set-exit-if-changed', '.'], path.join(root, unit.dir));
    case 'analyze':
      return () => run(toolPath(isFlutter ? 'flutter' : 'dart'), ['analyze'], path.join(root, unit.dir));
    case 'test': {
      if (!existsSync(path.join(unit.dir, 'test'))) {
        console.log(`(${unit.name}) no test directory, skipped`);
        return null;
      }
      return () => run(toolPath(isFlutter ? 'flutter' : 'dart'), ['test'], path.join(root, unit.dir));
    }
    default:
      return null;
  }
}

try {
  if (action === 'clean') {
    for (const target of ['artifacts']) {
      const full = path.join(root, target);
      if (existsSync(full)) {
        console.log(`remove ${target}`);
        rmSync(full, {recursive: true, force: true});
      }
    }
    for (const unit of units) {
      for (const target of ['build', '.dart_tool']) {
        const full = path.join(root, unit.dir, target);
        if (existsSync(full)) {
          console.log(`remove ${path.relative(root, full)}`);
          rmSync(full, {recursive: true, force: true});
        }
      }
    }
    process.exit(0);
  }

  if (action === 'dev-api') {
    run('go', ['run', './cmd/server'], path.join(root, 'apps/api'));
    process.exit(0);
  }

  if (action === 'migrate') {
    // Forward migrate flags (e.g. --dir=supabase/migrations) but never the
    // package selector, which go run would treat as its own argument.
    const passthrough = args.slice(1).filter((arg) => !arg.startsWith('--package='));
    run('go', ['run', './cmd/migrate', ...passthrough], path.join(root, 'apps/api'));
    process.exit(0);
  }

  if (action === 'fixtures') {
    run('go', ['run', './cmd/fixtures'], path.join(root, 'apps/api'));
    process.exit(0);
  }

  if (action === 'test-race' && packageName !== 'api') {
    console.error('test-race requires --package=api');
    process.exit(2);
  }

  if (action === 'format-check') {
    // gofmt exits zero even when it lists files, so collect and decide here.
    let dirty = '';
    for (const unit of ordered(selected)) {
      if (unit.kind !== 'go') continue;
      const cwd = path.join(root, unit.dir);
      console.log(`\n$ (${path.relative(root, cwd)}) gofmt -l .`);
      const output = execFileSync('gofmt', ['-l', '.'], {
        cwd,
        encoding: 'utf8',
        env: toolEnv(),
      }).trim();
      if (output) dirty += `${output}\n`;
    }
    if (dirty) {
      console.error(`Files need gofmt:\n${dirty}`);
      process.exit(1);
    }
  }

  let ranSomething = false;
  for (const unit of ordered(selected)) {
    const command = unitCommand(unit, action);
    if (!command) {
      if (action === 'build') {
        console.log(`skip build: ${unit.name} (no standalone compiled artifact; use build-ios/build-android)`);
      }
      continue;
    }
    command();
    ranSomething = true;
  }
  if (action === 'build' && !ranSomething) {
    console.error('No buildable unit selected.');
    process.exit(1);
  }
} catch (error) {
  if (error instanceof Error && error.message.startsWith('Cycle')) {
    console.error(error.message);
    process.exit(1);
  }
  process.exit(typeof error.status === 'number' ? error.status : 1);
}
