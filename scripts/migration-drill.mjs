#!/usr/bin/env node
// Rehearses the identity-preserving migration against a scratch database. The
// point is to prove the dangerous part before it happens for real: Auth ids
// must survive a restore, so users.* rows are dumped from the local stack,
// reloaded into a throwaway database, and compared by id and display name.
import {execFileSync} from 'node:child_process';
import process from 'node:process';

import {goDir, root, toolEnv, toolPath} from './toolchain.mjs';

const container = process.env.DRILL_CONTAINER ?? 'supabase_db_daily-gallery';
const database = process.env.DRILL_DATABASE ?? 'daily_gallery_drill';
const superuser = process.env.DRILL_SUPERUSER ?? 'postgres';
const scratch = `postgresql://${superuser}:postgres@127.0.0.1:54322/${database}`;

function psql(sql, {target = 'postgres', database: db = 'postgres'} = {}) {
  return execFileSync(
    'docker',
    ['exec', '-i', container, 'psql', '-U', superuser, '-d', db, '-v', 'ON_ERROR_STOP=1', '-tA', '-c', sql],
    {encoding: 'utf8', env: toolEnv()},
  ).trim();
}

function step(name, fn) {
  process.stdout.write(`\n=== ${name} ===\n`);
  const result = fn();
  if (result !== undefined) console.log(result);
}

try {
  step('create scratch database', () => {
    psql(`drop database if exists ${database} with (force);`);
    psql(`create database ${database};`);
    return `scratch database ${database} ready (${targetOf(scratch)})`;
  });

  step('restore a backup of the local stack into the scratch database', () => {
    const dump = execFileSync('docker', [
      'exec', '-i', container, 'pg_dump', '-U', superuser, '-d', 'postgres',
      '--schema=public', '--schema=supabase_migrations',
      '--no-owner', '--no-privileges', '--inserts',
    ], {encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, env: toolEnv()});
    // A fresh database already owns an empty public schema; keep the dump's
    // other statements without failing on that one.
    const sanitized = dump.replace(/^CREATE SCHEMA public;$/gm, '');
    execFileSync('docker', [
      'exec', '-i', container, 'psql', '-U', superuser, '-d', database, '-v', 'ON_ERROR_STOP=1', '-q',
    ], {input: sanitized, env: toolEnv()});
    return `restored public schema (${sanitized.length} bytes)`;
  });

  step('replay versioned migrations on the restored copy', () => {
    execFileSync(toolPath('go'), ['run', './cmd/migrate'], {
      cwd: goDir,
      stdio: 'inherit',
      env: toolEnv({DATABASE_URL: scratch}),
    });
  });

  step('compare every identity against the source database', () => {
    const query = `select id::text || '|' || display_name from users order by id;`;
    const source = psql(query);
    const restored = psql(query, {database});
    if (source !== restored) {
      throw new Error(`restored identities differ from the source:\n${restored}`);
    }
    const count = source.split('\n').filter(Boolean).length;
    return `${count} identities restored with identical uuid + display_name`;
  });

  step('long display names survive the widened check', () => {
    const family = '👨‍👩‍👧‍👦';
    const name = family.repeat(30); // 30 grapheme clusters, far beyond 80 code points
    const id = psql(`select id from users order by id limit 1;`, {database});
    const sql = `update users set display_name = '${name}' where id = '${id}';
      select char_length(display_name) from users where id = '${id}';`;
    const length = psql(sql, {database});
    return `30-family-emoji name stored for ${id} (${length} code points)`;
  });

  step('drop scratch database', () => {
    psql(`drop database if exists ${database} with (force);`);
    return 'scratch database removed';
  });

  console.log('\nmigration drill passed: ids survive dump/restore, widened names fit.');
} catch (error) {
  console.error(`\nmigration drill failed: ${error.message}`);
  try {
    psql(`drop database if exists ${database} with (force);`);
  } catch {
    // The container may be gone; nothing else to clean up.
  }
  process.exit(1);
}

function targetOf(url) {
  return url.replace(/:[^:@/]+@/, ':***@');
}
