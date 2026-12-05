# Build evidence

Date: 2026-11-12.

| Artifact | Command | Result |
| --- | --- | --- |
| Go API binary | `make build` → `artifacts/api/server` | built |
| Container image | `docker build -t daily-gallery-api:local apps/api` | built, `linux/arm64` |
| Image digest | `docker inspect` | `sha256:66f9402534059be63750377be445ae6d36286c95f8084544de2d515652ad1601` |
| Container smoke | `node scripts/image.mjs smoke` | `/v1/health` → 200, anonymous `/v1/me/bootstrap` → 401 |
| Go checks | `make format-check analyze test test-race` | clean / passing |
| Dart checks | `make format-check analyze test` | clean / passing (widget, golden and latency suites) |
| Build inputs | `make test-build` | workspace/locks/Go build/CI targets consistent |
| Migration drill | `node scripts/migration-drill.mjs` | 9 identities restored unchanged, widened name intact |
| Registration e2e (headless) | `make registration-e2e` | migrate + Go suites + Flutter suites, synthetics purged |
| iOS IPA | — | **not built**: no signing identity or provisioning profile |
| Android AAB | — | **not built**: no release keystore; only debug builds are possible |

The container image is a multi-stage build on `golang:1.27.3-alpine` with an
`alpine:3.22` runtime, non-root UID 10001, and a `HEALTHCHECK` against
`/v1/health`. The Go binaries are built with `-trimpath` and `CGO_ENABLED=0`.

## Final gate (2026-11-12)

Run after the last source change, all exit 0:

```
make format-check        # dart format --set-exit-if-changed + gofmt -l
make analyze             # go vet ./... + dart analyze + flutter analyze
make test                # Go unit tests + flutter test (31 tests: widget, golden, controller)
make test-race           # go test -race ./... against the local database
PACKAGE=api make test-integration   # migrations + internal + compat + integration suites
make test-build          # Pub is Dart-only, locks present, Go builds, CI uses Make
make gateway-check       # self-hosted Auth compose validates (Compose v2 or v1)
make registration-e2e     # the story end to end, headless stages only
node scripts/verify-workspace.mjs   # Go API outside Pub, lockfiles, build
node scripts/check-secrets.mjs      # 288 files, no leaks
node scripts/image.mjs build && node scripts/image.mjs smoke
```

The smoke run used image digest
`sha256:66f9402534059be63750377be445ae6d36286c95f8084544de2d515652ad1601`
and reported `Container smoke OK: daily-gallery-api:local answered /v1/health
and rejected anonymous bootstrap.`

`make registration-e2e` finished with `ok …/test/integration 4.006s` and
`Flutter +24: All tests passed!`, and listed only the device-gated stages
(iOS/Android E2E, `psql` cleanup) as not run.

CI (`.github/workflows/ci.yml`) calls the Make targets only: `format-check`,
`analyze`, `test`, `test-build` in the checks job, and `test-integration
PACKAGE=api` against a Postgres service in the integration job. The
Auth-dependent integration suite skips itself when no configuration is present
rather than pretending to pass.
