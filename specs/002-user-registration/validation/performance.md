# Performance evidence

Date: 2026-11-12.

Measured, on this machine, against the local Supabase stack (GoTrue v2.197.0,
PostgreSQL 15 via the Supabase CLI, API in-process with `httptest`).

## SC-003 — field errors within 300 ms

| Scenario | Measurement | Target | Status |
| --- | --- | --- | --- |
| Local validation, 2000 runs (`packages/domain/test/registration_latency_test.dart`) | p95 < 5 ms, slowest < 50 ms (asserted) | ≤300 ms | pass |
| 30-family-emoji username, 200 validations | < 1000 ms total (asserted) | ≤300 ms per edit | pass |
| Widget path: blur → message visible | immediate recompute on blur, then 300 ms debounce (`register_validation_test.dart`, "clears the error after the debounce") | ≤300 ms | pass |

The 300 ms figure is a debounce ceiling, not a compute cost: validation itself
is sub-millisecond, so the message appears on the next frame after the timer.

## SC-005 — acceptance under five seconds

`apps/api/test/integration/registration_latency_test.go` drives eight real
submissions (unique addresses, persisted IP budget reset first) through the
router into the running Auth container:

```
acceptance latency: n=8 p50=74.606292ms p95=164.2155ms max=164.2155ms
```

Target p95 ≤5 s. With eight samples the slowest run is used as the p95 bound, so
the assertion is conservative. The response is issued after the profile row is
written and the confirmation email is accepted by the provider; email delivery
time is not part of the budget and Mailpit latency is **not** counted.

## SC-001 — 90% finish within two minutes

Not measured. It needs real first-time participants on a device. The device
stage that records the timing exists and is analysed cleanly, but it cannot run
here:

- `apps/mobile/integration_test/registration_performance_test.dart` (field-error
  and acceptance budgets on hardware)
- `flutter devices` reports no attached device, so the test was neither executed
  nor reported as passing.

## Other

| Scenario | Measurement | Status |
| --- | --- | --- |
| Container smoke | `/v1/health` answered within ~2 s of start; anonymous bootstrap rejected with 401 | pass |
| Registration while the provider is down | 202 returned, intent keeps `MAIL_UNAVAILABLE`, worker retries | pass (integration) |
