# Registration acceptance evidence (US1)

Date: 2026-11-12. Environment: local Supabase stack (GoTrue
`sha256:1736a63078f5…`, PostgreSQL 15.19), Go API built from this working tree.

## Backend contract runs

`make test-integration` (DATABASE_URL from `.env`, `SUPABASE_INTERNAL_URL=http://127.0.0.1:54321`):

| Suite | Result | What it pins |
| --- | --- | --- |
| `go test ./internal/registration/` | pass | shared validation cases, grapheme conformance (≥500 cases from `GraphemeBreakTest.txt`), 30-family-emoji username |
| `go test ./test/compat/` | pass | spaces/invite/sharing/attempts/timeline semantics, 24h/168h boundaries, cursor scope |
| `go test ./internal/auth/` | pass | gateway allowlist, legacy OTP routing, limiter, generic failures |
| `go test ./test/integration/` | pass (17 tests) | full registration saga against GoTrue + PostgreSQL: happy path, duplicate/confirmed address, lease recovery, nonce mismatch, concurrency, transport rules, field codes, boundaries, enumeration shape, status/replay/resend/rate limits, acceptance latency |

## Manual end-to-end (synthetic account `happy.three@example.com`)

1. `POST /v1/auth/registrations` with an `Idempotency-Key` → `202` with
   `status=accepted`, a receipt and `expires_at` (24h). No session, no
   existence hint.
2. `GET /v1/auth/registrations/status` with `X-Registration-Receipt` → `200`
   with the same shape. An unknown/expired receipt returns `410`.
3. Mailpit (`:54324`) received "Confirm your Daily Gallery email address";
   the template carried a six-digit code and the confirmation link.
4. `POST http://127.0.0.1:54321/auth/v1/verify` with `type=signup` and that
   code → `200` with an access token, proving `AUTOCONFIRM=false` does not
   block the six-digit path.
5. `users` held the three synthetic rows with the requested `display_name`
   values and the same UUIDs the app had pre-generated, so the profile was
   bound to the Auth identity rather than overwritten.

`GET /v1/me/bootstrap` is covered by router tests for the `401`/`403`/`503`
branches; the successful branch was exercised manually as part of the flow
above after the JWKS URL fix (`SUPABASE_INTERNAL_URL` must be reachable from the
API, not the LAN address).

## Automated client and widget coverage

`flutter test test/auth test/screens test/golden` (all passing, no device
needed):

| Suite | Tests | What it pins |
| --- | --- | --- |
| `test/auth/registration_happy_path_test.dart` | 6 | valid submit hits `/v1/auth/registrations` with an idempotency key and no bearer token; only receipt/expiry/email reach storage; key reuse vs refresh on changed address; server `422` mapped to fields; unreachable server; local failure sends nothing |
| `test/auth/registration_recovery_test.dart` | 9 | receipt restore and expiry, `410` clearing, `429` countdown, resend cooldown and headers, verify clearing the store |
| `test/screens/register_validation_test.dart` | 9 | pristine silence, blur, submit + first-error focus, debounce, password linkage, visibility toggles, autofill, 30-emoji name, no request for an invalid form |
| `test/golden/registration_screens_golden_test.dart` | 5 | rendered form (pristine/errors/filled), confirmation screen, 200% text scale |

The widget suites inject a `ReceiptStore` so no keychain or session is required;
`AuthController` is built with `AuthClientOptions(autoRefreshToken: false)` so
the Supabase SDK does not try to refresh in tests.

## Not run

- `apps/mobile/integration_test/registration_test.dart` (the real app against a
  live API and Auth container) is written and analyses cleanly, but no
  simulator, emulator or physical device is attached, so it was not executed and
  is not claimed as passing.
