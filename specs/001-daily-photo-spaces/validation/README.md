# Validation index

This directory holds runtime evidence for the feature. Only results that were
actually produced are recorded; everything else is marked as blocked with the
reason.

| Document | Scope | State |
| --- | --- | --- |
| `builds.md` | toolchain, analysis, tests, API binary, HTTP smoke test, APK | partially executed |
| this file | sharing / map / invites / visual / performance / security | not executed here |

## Not executed in this environment

- **Sharing (T043, T031–T035 runtime):** needs a physical iOS/Android device
  with photo-library permission, a live API + storage, and background execution.
  No devices are attached and no Supabase stack is running.
- **Map (T053):** needs a MapTiler key and network access for tiles; no key is
  provisioned. The map screen compiles, but no rendered screenshots exist.
- **Invites (T061):** needs the invitations migration applied to a live
  database and two accounts; the Supabase CLI is unavailable, so the SQL has
  never run.
- **Visual review (T067):** depends on the running app and backend above.
  `validation/screenshots/` is intentionally empty rather than filled with
  simulated images.
- **Performance (T065):** SC-001/SC-009 completion rates and p95 timings cannot
  be measured without participants, devices, and a deployed backend.
- **Security (T066):** JWT audience, non-member 404, signed-URL rejection, GPS
  byte inspection and physical-deletion timing are implemented in code and
  covered by unit/static checks where possible, but the end-to-end evidence
  requires the live stack.

## What *can* be concluded

`make check-tools`, formatting, `dart analyze` for all Dart packages,
`flutter analyze`, `dart test` (domain 19, api_client 4, api 12),
`flutter test` (2), the compiled API binary, and `GET /v1/health` all pass.
These prove the code compiles and the pure logic behaves as tested; they do not
prove database, storage, map-tile, permission, or device behaviour.
