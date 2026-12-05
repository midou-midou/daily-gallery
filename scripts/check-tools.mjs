#!/usr/bin/env node
// Verifies the pinned toolchain. Every failure is reported; nothing is auto-installed.
import {execFileSync} from 'node:child_process';

import {goDir, readPinnedVersion, root, toolEnv, toolPath} from './toolchain.mjs';

const expected = {
  node: readPinnedVersion('.node-version'),
  flutter: readPinnedVersion('.flutter-version'),
  go: readPinnedVersion('.go-version'),
  pnpm: '11.3.0',
  dart: '3.13.0',
};

const failures = [];

function capture(cmd, args, cwd = root) {
  try {
    return execFileSync(cmd, args, {
      cwd,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'pipe'],
      env: toolEnv(),
    }).trim();
  } catch (error) {
    return error.stdout?.trim() || null;
  }
}

const nodeVersion = process.versions.node;
if (nodeVersion !== expected.node) {
  failures.push(`Node ${expected.node} required, running ${nodeVersion}. Install it (Volta reads package.json "volta", or .node-version for fnm/asdf).`);
}

const pnpmVersion = capture('pnpm', ['--version']);
if (pnpmVersion !== expected.pnpm) {
  failures.push(`pnpm ${expected.pnpm} required, found ${pnpmVersion ?? 'none'}. Run "corepack prepare pnpm@${expected.pnpm} --activate".`);
}

let flutterVersion = null;
let dartVersion = null;
const flutterMachine = capture(toolPath('flutter'), ['--version', '--machine']);
if (flutterMachine) {
  try {
    const parsed = JSON.parse(flutterMachine);
    flutterVersion = parsed.frameworkVersion ?? null;
    dartVersion = parsed.dartSdkVersion ?? null;
  } catch {
    failures.push('flutter --version --machine did not return JSON; run "flutter doctor" once.');
  }
}
if (!flutterVersion) {
  failures.push(`Flutter ${expected.flutter} required, not found. Install that exact stable release; do not substitute latest.`);
} else if (flutterVersion !== expected.flutter) {
  failures.push(`Flutter ${expected.flutter} required, found ${flutterVersion}.`);
}

const dartRaw = capture(toolPath('dart'), ['--version']);
if (!dartVersion) {
  const match = dartRaw ? /Dart SDK version:\s*(\S+)/.exec(dartRaw) : null;
  dartVersion = match?.[1] ?? null;
}
if (!dartVersion) {
  failures.push(`Dart ${expected.dart} required (bundled with Flutter ${expected.flutter}), not found.`);
} else if (dartVersion !== expected.dart) {
  failures.push(`Dart ${expected.dart} required, found ${dartVersion}.`);
}

// The installed Go may be older: GOTOOLCHAIN=auto switches to the version
// pinned in .go-version and apps/api/go.mod. Report what actually compiles.
const systemGo = capture('go', ['version'], goDir);
const effectiveGo = capture('go', ['env', 'GOVERSION'], goDir);
const goMatch = /go(\d+\.\d+\.\d+)/.exec(effectiveGo ?? '');
if (!goMatch) {
  failures.push(`Go ${expected.go} required, no usable go binary found (need Go >= 1.21 to bootstrap the pinned toolchain).`);
} else if (goMatch[1] !== expected.go) {
  failures.push(`Go ${expected.go} required, effective toolchain is ${goMatch[1]}. Set GOTOOLCHAIN=auto or install ${expected.go}.`);
}

if (failures.length > 0) {
  console.error('Toolchain check failed:');
  for (const line of failures) console.error(`  - ${line}`);
  console.error('\nRequired versions are recorded in .node-version, .flutter-version, .go-version and package.json (volta).');
  process.exit(1);
}

console.log(
  `Toolchain OK: node ${nodeVersion}, pnpm ${pnpmVersion}, flutter ${flutterVersion}, dart ${dartVersion}, go ${goMatch[1]} (system ${systemGo ?? 'unknown'})`,
);
