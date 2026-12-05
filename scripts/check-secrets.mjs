#!/usr/bin/env node
// Secret-boundary audit. Fails when a server-only credential can reach a
// client bundle, a log line, or the API image, and when a real .env is
// committable. Every finding names the file and the reason.
import {execFileSync} from 'node:child_process';
import {readFileSync, readdirSync, statSync} from 'node:fs';
import path from 'node:path';
import process from 'node:process';

import {root} from './toolchain.mjs';

const skipDirs = new Set([
  '.git',
  '.tools',
  '.dart_tool',
  '.gradle',
  'node_modules',
  'build',
  'artifacts',
  'coverage',
  'Pods',
  '.idea',
]);

const clientTrees = ['apps/mobile', 'packages', 'contracts'];
const serverOnly = [
  'SUPABASE_SERVICE_ROLE_KEY',
  'AUTH_ADMIN_KEY',
  'RECEIPT_HMAC_KEY',
  'INVITE_SECRET_KEY',
  'JWT_SECRET',
];
const finding = [];
const note = (message) => finding.push(message);

function walk(dir, out = []) {
  for (const entry of readdirSync(dir, {withFileTypes: true})) {
    if (entry.name.startsWith('.') && entry.name !== '.env.example' && entry.name !== '.gitignore') {
      if (entry.isDirectory() && skipDirs.has(entry.name)) continue;
      if (entry.isDirectory()) continue;
    }
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (skipDirs.has(entry.name)) continue;
      walk(full, out);
    } else if (entry.isFile()) {
      out.push(full);
    }
  }
  return out;
}

const isBinary = (buffer) => buffer.includes(0);

let tracked = [];
try {
  tracked = execFileSync('git', ['ls-files'], {cwd: root, encoding: 'utf8'}).split('\n').filter(Boolean);
} catch {
  tracked = [];
}
const hasGit = (() => {
  try {
    execFileSync('git', ['rev-parse', '--git-dir'], {cwd: root, stdio: 'ignore'});
    return true;
  } catch {
    return false;
  }
})();

// 1. A real .env must never be tracked, and must be ignored while untracked.
const envFiles = tracked.filter((file) => /(^|\/)\.env($|\.)/.test(file) && !file.endsWith('.env.example'));
for (const file of envFiles) note(`${file}: a real .env file is tracked; only .env.example may be committed`);

if (hasGit) {
  const ignored = execFileSync('git', ['check-ignore', '.env'], {cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore']});
  if (!ignored.trim()) note('.gitignore must ignore .env');
}

// 2. Client trees must never reference server-only secret names or admin keys.
const files = walk(root).filter((file) => {
  const relative = path.relative(root, file);
  if (skipDirs.has(relative.split(path.sep)[0])) return false;
  // Local env files hold real values by design; rule 1 only cares that they
  // are untracked, and their contents must never reach the audit output.
  const base = path.basename(relative);
  return base !== '.env' && !(base.startsWith('.env.') && base !== '.env.example');
});

for (const file of files) {
  const relative = path.relative(root, file);
  const buffer = readFileSync(file);
  if (isBinary(buffer) || buffer.length > 2_000_000) continue;
  const text = buffer.toString('utf8');

  if (clientTrees.some((tree) => relative === tree || relative.startsWith(`${tree}${path.sep}`))) {
    for (const name of serverOnly) {
      if (text.includes(name)) note(`${relative}: client-facing code references ${name}`);
    }
    if (/AUTH_INTERNAL_URL/.test(text)) note(`${relative}: client-facing code references AUTH_INTERNAL_URL`);
  }

  // 3. JWTs are real credentials unless a test explicitly marks them synthetic.
  const jwt = /eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}/.exec(text);
  if (jwt) {
    const isTest = /(^|\/)(test|tests|__tests__|fixtures)(\/|$)/.test(relative) || /_test\.go$|\.test\.(mjs|ts|js)$/.test(relative);
    if (!isTest || !/synthetic/i.test(text)) {
      note(`${relative}: looks like a literal JWT credential; move it to runtime env or mark synthetic test data`);
    }
  }

  // 4. Server logs must not interpolate request bodies, passwords, OTPs or receipts.
  if (relative.endsWith('.go') && !relative.endsWith('_test.go')) {
    for (const [index, line] of text.split('\n').entries()) {
      const logs = /(log\.|slog\.|fmt\.(Print|Fprint|Errorf)|logger\.)/.test(line);
      if (!logs) continue;
      if (/\b(password|passwordConfirmation|otp|code|receipt|idempotencyKey)\b\s*[,)]/.test(line) && !/redact/i.test(line)) {
        note(`${relative}:${index + 1}: log line interpolates a secret-bearing value`);
      }
      if (/\bbody\b|ReadAll|requestBody/.test(line) && /%v|%s|\+/.test(line)) {
        note(`${relative}:${index + 1}: log line may print a request body`);
      }
    }
  }
}

// 5. The image must not carry .env or private keys.
const dockerignore = path.join(root, 'apps/api', '.dockerignore');
try {
  const ignore = readFileSync(dockerignore, 'utf8');
  for (const pattern of ['.env', '*.pem', '*.key']) {
    if (!ignore.split('\n').some((line) => line.trim() === pattern)) {
      note(`apps/api/.dockerignore: missing "${pattern}" exclusion`);
    }
  }
} catch {
  note('apps/api/.dockerignore: missing; the image would ship the whole tree');
}

if (finding.length > 0) {
  console.error('Secret boundary violations:');
  for (const line of finding) console.error(`  - ${line}`);
  process.exit(1);
}

console.log(`Secret boundary OK: ${files.length} files scanned, no client/server credential leaks detected.`);
