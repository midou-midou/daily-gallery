# Security evidence

Date: 2026-11-10.

## Enumeration resistance

- Every accepted registration returns the same `202` body, receipt shape and
  message; no session, `user_id`, Auth error or existence flag is exposed.
- `status` and `resend` never distinguish new from existing addresses aside from
  the valid receipt required to call them.
- `POST /v1/auth/login-code` answers identically for confirmed, unconfirmed and
  unknown addresses; unknown addresses create nothing.
- Rate limits are counted before any existence lookup.

## Gateway surface

Implemented in `apps/api/internal/auth/gateway.go`; exercised by
`apps/api/internal/auth/gateway_test.go`:

| Endpoint | Decision |
| --- | --- |
| `POST /verify` | forwarded |
| `POST /token` | forwarded only for `grant_type=refresh_token` |
| `POST /logout` | forwarded |
| `GET /user`, `/settings`, `/.well-known/jwks.json` | forwarded |
| `POST /otp` | served by the gateway (no bypass of the confirmation flow) |
| `POST /signup`, `/resend`, `/admin/*`, `PATCH /user`, `POST /token?grant_type=password` | `403 FORBIDDEN`, never forwarded |

The test asserts the upstream sees exactly zero requests for denied paths.

## Secrets

- `scripts/check-secrets.mjs` scans 251 files: it rejects admin/service/receipt/
  invite/JWT secrets in `apps/mobile`, `packages`, `contracts` and `deploy`, and
  requires `.env` to be git-ignored and the API image to exclude `.env`/keys.
- Logs redact the database URL (`config.RedactedSummary`) and never interpolate
  passwords, OTPs, receipts or request bodies; the secret scanner checks the Go
  logging call sites.
- The container runs as UID 10001 on a read-only root filesystem in
  `deploy/auth-gateway/compose.yaml` with `no-new-privileges`.

## Not verified

- TLS termination, WAF and production network policy: no production environment
  exists here. The Auth origin port is unpublished in the compose file, but that
  topology has not been deployed.
- A penetration test of the gateway under load was not run.
