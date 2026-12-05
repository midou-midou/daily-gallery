#!/usr/bin/env node
// Single place that knows where the pinned toolchains live and how to reach
// them. Every other script imports this instead of guessing at PATH entries.
import {readFileSync} from 'node:fs';
import path from 'node:path';
import process from 'node:process';

export const root = path.resolve(new URL('..', import.meta.url).pathname);

// The Go module lives under apps/api and its cache must stay inside the
// checkout: the sandbox used for local development denies writes to $HOME.
export const goDir = path.join(root, 'apps', 'api');
export const goModuleCache = path.join(root, '.tools', 'gopath', 'pkg', 'mod');

/**
 * Environment for every child process. Explicit values win over these
 * defaults so CI can point at preinstalled caches.
 */
export function toolEnv(extra = {}) {
  const env = {...process.env, ...extra};
  const pathParts = [
    path.join(root, '.tools', 'flutter', 'bin'),
    path.join(root, '.tools', 'dart-sdk', 'bin'),
    env.PATH,
  ].filter(Boolean);
  env.PATH = pathParts.join(path.delimiter);
  env.GOPATH ??= path.join(root, '.tools', 'gopath');
  env.GOCACHE ??= path.join(root, '.tools', 'gocache');
  env.GOMODCACHE ??= goModuleCache;
  env.GOTOOLCHAIN ??= 'auto';
  // The pinned Flutter build aborts inside its analytics handler when
  // ~/.dart-tool is not writable, so opt out of telemetry before it starts.
  env.FLUTTER_SUPPRESS_ANALYTICS ??= 'true';
  // The Pub cache must stay inside the checkout for the same reason as Go's.
  env.PUB_CACHE ??= path.join(root, '.tools', 'pub-cache');
  env.CI ??= 'true';
  return env;
}

/** Absolute path of a tool shipped inside .tools, or the bare name. */
export function toolPath(name) {
  const candidates = {
    flutter: path.join(root, '.tools', 'flutter', 'bin', 'flutter'),
    dart: path.join(root, '.tools', 'flutter', 'bin', 'dart'),
  };
  return candidates[name] ?? name;
}

export function readPinnedVersion(file) {
  return readVersion(path.join(root, file));
}

function readVersion(file) {
  return readFileSync(file, 'utf8').trim();
}
