# Daily Gallery

A private "one photo a day" space for couples, friends and family. Each member
publishes at most one photo per rolling 24 hours into a shared space; every
photo disappears after seven days, and locations are attached only when a
member explicitly adds them.

- **Mobile:** Flutter 3.47.0 (iOS 15+, Android 24+)
- **API:** Go 1.27.3 (`net/http` + GORM), static binary, container image
- **Data:** PostgreSQL (Supabase) with a private media bucket
- **Shared packages:** `domain` (DTOs + policies), `api_client` (pure Dart),
  `design_system` (theme + components)

## Repository layout

```
apps/mobile/            Flutter app (auth, timeline, map, sharing, invites)
apps/api/               Go API (net/http + GORM), cmd/worker, fixtures, Dockerfile
packages/domain/        DTOs, 24h/168h/location policies, source digest
packages/api_client/    Typed pure-Dart API client (TokenStore port)
packages/design_system/ Warm paper theme + shared widgets
scripts/                Workspace, toolcheck, fixtures, services entry points
supabase/               Migrations, seed, local config
```

## Prerequisites

| Tool | Version | Notes |
| --- | --- | --- |
| Flutter | 3.47.0 | Dart 3.13.0 ships with it; `.flutter-version` |
| Go | 1.27.3 | `.go-version`; the module is `apps/api/go.mod` |
| Node | 24.22.2 | `.node-version`, also pinned in `package.json#volta` |
| pnpm | 11.3.0 | `packageManager` field |
| GNU Make | 3.81+ | macOS default is sufficient |
| Supabase CLI | pinned when added | needed only for local DB/services |
| Xcode / Android SDK | iOS 15+ / API 24+ | release builds need signing |

The repository ships `.tools/` (gitignored) with the exact Flutter and Node
builds used here. Prepend them to `PATH`, and redirect Flutter/Dart caches when
`$HOME` is not writable:

```sh
export PATH="$PWD/.tools/node-v24.22.2-darwin-arm64/bin:$PWD/.tools/flutter/bin:$PWD/.tools/dart-sdk/bin:$PATH"
export HOME="$PWD/.tools/home" PUB_CACHE="$PWD/.tools/pub-cache"
```

`make check-tools` fails loudly when a version does not match; it never falls
back to `latest`. The Go toolchain and module cache must live inside the
workspace when `$HOME` is read-only:

```sh
export GOPATH="$PWD/.tools/gopath" GOCACHE="$PWD/.tools/gocache" \
       GOMODCACHE="$PWD/.tools/gopath/pkg/mod" GOTOOLCHAIN=auto
```

### Android build environment

Android builds use the workspace-local SDK in `.tools/android-sdk` (platforms
34–36, build-tools 36.1.0, NDK r28c, CMake 3.22.1) and a generated debug key.
`apps/mobile/android/local.properties` (gitignored) points at them through
`sdk.dir`, `workspace.ndk.dir` and `workspace.debug.keystore`; generate the key
once with:

```sh
keytool -genkeypair -keystore .tools/debug.keystore -storepass android \
  -alias androiddebugkey -keypass android -dname "CN=Android Debug,O=Android,C=US" \
  -keyalg RSA -keysize 2048 -validity 10000
```

When `$HOME` is not writable, also export
`GRADLE_USER_HOME="$PWD/.tools/gradle-home"`. Release builds still require a
real signing key and are not produced by `make build-android`.

## First run

```sh
cp .env.example .env          # fill in Supabase project values
make check-tools              # verify Flutter/Dart/Node/pnpm versions
make bootstrap                # pnpm install + flutter pub get (frozen when lockfiles exist)
make services-up              # local Supabase stack (requires Supabase CLI)
make db-reset                 # apply migrations + seed (destructive, local only)
make fixtures                 # demo accounts, a space and photos (local only)
make dev-api                  # API on http://192.168.126.46:8080 (binds 0.0.0.0)
make apk-debug                # debug APK with .env values baked in
make run-ios                  # or make run-android
make registration-e2e         # migrate + registration suites (headless) + synthetic cleanup
make gateway-check            # validate the self-hosted Auth compose file
make test-build               # workspace/lockfile/Go-build/CI consistency
```

`make registration-e2e` is the one-command proof for the registration feature:
it migrates the local database, runs the Go unit and integration suites against
the running Auth container, runs the Flutter widget, golden and controller
suites, then reports the device-only stages it could not run. It refuses to run
outside `ENV=local` because it creates synthetic accounts.

`make fixtures` (local only) seeds two accounts, one shared space and demo
photos with matching deletion jobs, then prints a development bearer token.

If Docker Desktop has a small disk, start only what the API needs:

```sh
SUPABASE_START_ARGS="-x studio,imgproxy,realtime,edge-runtime,logflare,vector,supavisor" make services-up
```

For server-side calls the API must reach Auth on loopback, not through the LAN
address a phone uses: set `SUPABASE_INTERNAL_URL=http://127.0.0.1:54321` in
`.env` (the scripts default to it) while `SUPABASE_URL` keeps the phone-facing
address.

The API binds `0.0.0.0`, so devices on the same Wi-Fi reach it at
`http://192.168.126.46:8080` (the default in `.env.example` and in the app's
`--dart-define` fallbacks). Local Supabase auth is expected at
`http://192.168.126.46:54321`.

### Configuration

`.env.example` documents every key: `ENV`, `API_PORT`, `API_PUBLIC_BASE_URL`,
`DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_INTERNAL_URL`, `SUPABASE_ANON_KEY`,
`SUPABASE_SERVICE_ROLE_KEY`, `JWT_SECRET`, `JWT_ISSUER`,
`SUPABASE_MEDIA_BUCKET`, `INVITE_SECRET_KEY`, `INVITE_LINK_BASE_URL`,
`MAPTILER_KEY`, `AUTH_INTERNAL_URL`, `AUTH_ADMIN_KEY`, `RECEIPT_HMAC_KEY`,
`REGISTRATION_REQUEST_BUDGET_MS`, `REGISTRATION_LEASE_SECONDS`,
`REGISTRATION_RESEND_COOLDOWN_SECONDS`, `WORKER_ENABLED`.

`WORKER_ENABLED=true` runs the cleanup and lease-recovery passes inside the API
process (the default for local development). Scaled deployments set it to
`false` and run `cmd/worker` as a single replica instead; both binaries ship in
the image. The API refuses to start when a required value is missing and
never logs secrets. Mobile build-time values are passed with `--dart-define`
(`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL`, `MAPTILER_KEY`,
`INVITE_LINK_BASE_URL`).

## Commands

| Command | What it does |
| --- | --- |
| `make help` | list targets |
| `make format-check` | `dart format --set-exit-if-changed` across packages |
| `make analyze` | `dart analyze` / `flutter analyze` per unit |
| `make test` | package tests, including Flutter widget tests |
| `make test-race` | `go test -race ./...` for the API |
| `PACKAGE=api make test-integration` | migrations + Go suites needing PostgreSQL/Auth |
| `make image-build` | build the API container image |
| `make container-smoke` | run the image against the local stack, probe `/v1/health` |
| `make build` | compile the API binary and every platform build |
| `make build-ios` / `make build-android` | release iOS / Android artifacts |
| `make clean` | remove only declared build outputs |
| `make verify-workspace` | dependency graph, scoping and command propagation checks |
| `PACKAGE=domain make test` | scope any target to one unit |

## API surface

All endpoints are under `/v1`; everything except `GET /v1/health` requires a
Supabase bearer token. Non-members receive `404` so space existence cannot be
enumerated.

```

Anonymous (no bearer token):

```
POST   /v1/auth/registrations         (Idempotency-Key: <uuid>)
GET    /v1/auth/registrations/status  (X-Registration-Receipt)
POST   /v1/auth/registrations/resend  (X-Registration-Receipt)
POST   /v1/auth/login-code            (existing accounts only)
```

Authenticated:

```
GET    /v1/health
GET    /v1/me/bootstrap               (confirmation + profile gate)
GET    /v1/spaces                     POST /v1/spaces
GET    /v1/spaces/:id/members         DELETE /v1/spaces/:id/membership
GET    /v1/spaces/:id/invite          POST /v1/spaces/:id/invite/reset
POST   /v1/memberships/join
GET    /v1/spaces/:id/sharing         PATCH /v1/spaces/:id/sharing
POST   /v1/spaces/:id/attempts
PUT    /v1/spaces/:id/attempts/:attempt/content
POST   /v1/spaces/:id/attempts/:attempt/complete
POST   /v1/spaces/:id/attempts/:attempt/cancel
GET    /v1/spaces/:id/photos          (signed cursor pagination)
GET    /v1/spaces/:id/photos/:photo
GET    /v1/spaces/:id/photos/:photo/media?variant=thumbnail
PATCH  /v1/spaces/:id/photos/:photo/location
GET    /v1/spaces/:id/map-photos?bbox=…
```

The mobile app never sends a bearer token to the registration endpoints, and the
API never returns a session from them: registration is accepted (202) with a
receipt, and the six-digit email code is verified through the Auth gateway.

### Local profile and sharing controls

The current local API exposes the account/profile and sharing-control contract
used by the Flutter client:

```
GET    /v1/health
POST   /v1/auth/dev-login             {"email":"alice@example.com"} | {"token":"dev-alice"}
GET    /v1/me/bootstrap               Authorization: Bearer dev-alice
POST   /v1/auth/logout
GET    /v1/spaces                     POST /v1/spaces
GET    /v1/spaces/:id/members
GET    /v1/spaces/:id/sharing         PATCH /v1/spaces/:id/sharing
GET    /v1/spaces/:id/invite          POST /v1/spaces/:id/invite/reset
POST   /v1/memberships/join
GET    /v1/spaces/:id/photos
GET    /v1/spaces/:id/map-photos
```

`dev-alice` and `dev-bob` are deterministic local tokens for two isolated demo
accounts. `GET /v1/me/bootstrap` returns `user.id`, `user.display_name` and
`user.email` with `Cache-Control: no-store`; the Flutter profile page and API
client are tested against that live response.


`/auth/v1` is served by the Go gateway, which forwards only `verify`, `token`
(refresh grant only), `logout`, `user`, `settings` and JWKS. `POST /auth/v1/otp`
is handled by the gateway: confirmed addresses get a sign-in code, unconfirmed
addresses only get the signup confirmation, unknown addresses create nothing.
Everything else is denied. See `deploy/auth-gateway/README.md`.

Uploads are limited to 20 MiB and 50 MP; every accepted image is decoded and
re-encoded from pixels, so EXIF/XMP/IPTC and GPS metadata never reach the
private bucket. Media is streamed through the authenticated API with
`Cache-Control: private, no-store`; storage keys are never returned.

## Background sharing

`ShareScheduler` registers an hourly Workmanager task. When automatic sharing is
enabled and due, it picks a random readable photo (skipping the last published
digest), uploads it, and completes the attempt. The foreground app runs the same
flow on launch and resume. Photo-library permission is always re-checked; the
originals are never modified.

## Verification status

Run in this workspace on 2026-11-10:

- `make format-check` — clean (`dart format --set-exit-if-changed`, `gofmt -l`)
- `make analyze` — clean (`go vet ./...`, `dart analyze`, `flutter analyze`)
- `go test ./...` and `go test -race ./...` — passing, including the Unicode
  grapheme conformance set and the shared registration cases
- `dart test` in `packages/domain` — 85 cases from
  `contracts/registration/validation-cases.json` plus the grapheme/RGI checks
- `flutter test` in `apps/mobile` — passing
- `make test-integration` — migrations applied, compat and validation suites
  green against the local PostgreSQL
- `node scripts/image.mjs smoke` — container answered `/v1/health` and rejected
  anonymous bootstrap
- Registration end to end against the local stack: `202` + receipt, confirmation
  mail in Mailpit with a six-digit code, `POST /auth/v1/verify` returned a
  session, `users.display_name` bound the requested username to the same UUID

Not verified here: iOS/Android device runs of the new screens (no simulator or
signing credentials), signed release artifacts, and the security/performance/
visual evidence runs — all are recorded with their blockers in
`specs/002-user-registration/validation/`.
