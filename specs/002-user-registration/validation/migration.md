# Migration evidence

Date: 2026-11-12.

## Schema migrations (applied locally)

`go run ./cmd/migrate` against the local stack:

```
skip 202610290001_core.sql … 202610290005_invitations.sql
apply 202611100000_auth_code_limits.sql
apply 202611100001_registration.sql
apply 202611100002_registration_limits.sql
migrations up to date
```

Incremental only: no reset was used, and existing UUIDs, foreign keys and rows
were left in place. `users.display_name`'s 80-codepoint check was replaced by a
non-blank text constraint so a 30-family-emoji display name (>80 codepoints)
stores intact; the migration never truncates or rewrites existing values.

The migration runner also reads `supabase_migrations.schema_migrations` when it
exists, so a database previously migrated by the Supabase CLI does not re-apply
the same files.

## Identity-preserving drill (`scripts/migration-drill.mjs`)

Run against the local stack, using the running Postgres container and a
throwaway database:

```
docker exec -i supabase_db_daily-gallery pg_dump -U postgres -d postgres \
  --schema=public --schema=supabase_migrations --no-owner --no-privileges --inserts
psql → create database daily_gallery_drill → restore the dump
DATABASE_URL=…/daily_gallery_drill go run ./cmd/migrate   # skip … skip, up to date
compare every users row by id || display_name
update one user to a 30-family-emoji name (210 code points)
drop database daily_gallery_drill
```

Result:

```
9 identities restored with identical uuid + display_name
30-family-emoji name stored for 07a3f334-… (210 code points)
migration drill passed: ids survive dump/restore, widened names fit.
```

This is the rehearsal for the dangerous part of the Auth move: a restored
backup keeps Auth ids, so `users.id` and every foreign key stay valid, and a
display name far beyond the old 80-codepoint limit survives the widened check.

## Auth migration

`deploy/auth-gateway/README.md` documents the topology, pinned image digests and
the manual outline (backup, restore with unchanged UUIDs, issuer and secret
change window, rollback). The compose file is validated by
`make gateway-check` (`docker compose config`); the stack itself is not started
by CI, and no production data was touched. There is no production environment in
this session, so the production cutover is not claimed.

## Business regression

`go test ./test/compat/` passed against the migrated database: space creation,
membership listing, invite get/join, sharing revision conflict, paused attempts,
timeline visibility (expired photos hidden), media paths in the payload, and
cross-space cursor rejection. `go test ./test/integration/` adds 17 registration
scenarios on the same database.
