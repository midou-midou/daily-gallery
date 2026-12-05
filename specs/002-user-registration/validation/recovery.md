# Recovery, retry and rate-limit evidence (US3)

Date: 2026-11-12.

## Implemented behaviour

- `registration_intents` carries `candidate_user_id` (pre-generated before the
  Auth call), `registration_nonce`, `state`, `lease_until` and the idempotency
  key. The row is created or claimed before any Auth call, so a crash leaves a
  recoverable record rather than an orphaned Auth user.
- `POST /v1/auth/registrations` never short-circuits on the receipt: it first
  claims/reads the intent, then advances `prepared → identity_created →
  profile_ready → confirmation_requested`. A replayed key with the same email
  and username returns the same shape; a different email/username returns `409
  IDEMPOTENCY_KEY_REUSED`.
- The password is only held in memory for the request. If the intent exists but
  the profile is not ready, the API returns `202` and the person reseeds the
  password by resubmitting; nothing restores a password from disk.
- `users.EnsureUser` uses `ON CONFLICT DO NOTHING` and then reads the row, so a
  retry never overwrites an existing `display_name`.
- Resend is bounded by a 60s cooldown and by `auth_code_events`
  (receipt/email 5/h, IP 20/h). `429` carries `Retry-After` and the client maps
  it to a countdown; counters are rows, so a restart cannot reset them.
- The Auth gateway's `POST /auth/v1/otp` uses the same limiter and can only send
  a signup confirmation to an unconfirmed address, so an existing unconfirmed
  password cannot be replaced through the legacy OTP route.

## Verified in this workspace

- `go test ./internal/auth/` proves the gateway allowlist, the OTP routing
  (confirmed → login code, unconfirmed → signup resend, unknown → nothing
  created) and the `429` shape.
- `go test ./test/compat/` proves the surviving business flows, including that a
  paused sharing state refuses new attempts before any media is touched.
- Migrations applied cleanly through `go run ./cmd/migrate`, including the
  auth-code-events table and the relaxed `display_name` constraint.
- `go test ./test/compat/ -run TestRecoverExpiredLeases` passes: an abandoned
  intent with an expired lease becomes `retryable_error` with no lease, while a
  completed intent is untouched. `cmd/worker` runs the same pass outside the API
  process for deployments that scale the API horizontally.

## Verified against the real stack

`apps/api/test/integration/` drives the crash windows by mutating the intent row
the way a killed process would leave it:

| Scenario | Test | Result |
| --- | --- | --- |
| lease expired mid-saga | `TestExpiredLeaseBecomesRetryable` | state → `retryable_error`, lease cleared |
| Auth user created, profile write lost | `TestInterruptedProfileWriteIsCompleted` | profile rebuilt with the right name, state advances |
| nonce or email no longer match the candidate | `TestRecoveryRefusesNonceMismatch` | no profile written, `profile_ready_at` stays NULL |
| another worker holds the lease | `TestRecoverySkipsAnIntentHeldByAnotherWorker` | zero recovered, no double write |
| two submissions race for one identity | `TestConcurrentSubmissionsCreateOneIdentity` | both 202, one intent, one user |
| same key, different address | `TestKeyReuseForAnotherAddressIsRejected` | 409 `IDEMPOTENCY_KEY_REUSED` |
| same address, new key | `TestDifferentKeyForSameAddressStaysAccepted` | 202, identity reused, username preserved |
| duplicate/confirmed address with a new password | `TestDuplicateEmailKeepsOriginalCredentials`, `TestConfirmedAddressCannotBeClearedByResubmission` | original password still authenticates, no overwrite |
| resend cooldown then second resend | `TestResendIsUniformAndCooledDown` | first 202, second 429 with `retry_after` |
| ten submissions then the eleventh | `TestRegisterRateLimitIsPersisted` | 202 ×10, then 429 `RETRY_LATER`; counter survives in SQL |

The rate-limit counters are rows in `auth_code_events`, so a restarted process
cannot reset them: `TestRegisterRateLimitIsPersisted` reads the row after the
refusal to prove it.

Client side, `apps/mobile/test/auth/registration_recovery_test.dart` (9 tests)
covers receipt restore, expired-receipt discard, `410` clearing the receipt,
network failure keeping the receipt and staying on the confirmation stage, the
`429` countdown from `details.retry_after`, and `markVerified` wiping the store.

## Not verified

- A real process kill between the Auth call and the profile write: the tests
  reproduce that state by editing the row, not by killing the API mid-request.
- Device recovery flow: `apps/mobile/integration_test/registration_recovery_test.dart`
  is written and analyses cleanly, but no device is attached, so it was not run.
- Legacy clients and direct Auth-origin calls were only proven in unit tests for
  the gateway (`TestGatewayDeniesUnlistedEndpoints`), not from a second device.
