# Build and verification evidence

Recorded 2026-10-29 on macOS 27.2 (arm64), Flutter 3.47.0 / Dart 3.13.0,
Node 24.22.2, pnpm 11.3.0, GNU Make 3.81. All commands ran from the repository
root with `.tools/` prepended to `PATH` and `HOME`/`PUB_CACHE` redirected into
the workspace.

## Executed

| Step | Command | Result |
| --- | --- | --- |
| Tool versions | `make check-tools` | `check-tools: ok` |
| Formatting | `dart format --set-exit-if-changed .` (via `make format-check`) | clean |
| Domain analysis/tests | `dart analyze` + `dart test` in `packages/domain` | 19 tests pass, no issues |
| Client analysis/tests | `dart analyze` + `dart test` in `packages/api_client` | 4 tests pass, no issues |
| API analysis/tests | `dart analyze` + `dart test` in `apps/api` | 12 tests pass, no issues |
| Mobile analysis/tests | `flutter analyze` + `flutter test` in `apps/mobile` | no issues, 2 widget tests pass |
| API binary | `dart compile exe apps/api/bin/server.dart -o /tmp/dg-api-server` | succeeded |
| API boot | binary with local env, `GET http://192.168.126.46:8080/v1/health` | `200 {"status":"ok",…}` |
| APK (debug) | `flutter build apk --debug` | succeeded: 191,517,680 B, SHA-256 `40369c802331cc66…` |

### API binary smoke test

The compiled binary starts, registers the health route without authentication,
and shuts down on SIGTERM. With no database reachable, the cleanup worker logs
`cleanup worker tick failed: SocketException …` instead of terminating the
process — the intended degradation.

`GET /v1/health` initially returned `401` because the auth middleware compared
`request.url.path` to `health` while Shelf reports `v1/health`. Fixed in
`apps/api/lib/src/http/middleware.dart`; the re-run returned `200`.

## Blocked or not executed

| Item | Blocker |
| --- | --- |
| Database-backed contract/integration tests (T029, T054, T061) | The local stack now runs (see below), but these tests have not been written yet. |
| iOS build / signed IPA | CocoaPods absent; system Ruby is 2.6.10 and the workspace sandbox cannot write to `$HOME`/`/opt/homebrew`. iOS build artifacts also exceed the remaining ~13 GiB free disk. |
| Signed AAB / release APK | No Android signing key or `key.properties`; only an unsigned debug APK can be produced. |
| Real-device permission flows, HEIC, background delivery, notifications | No physical devices attached. |
| MapTiler tiles and MapTiler attribution screenshots | Requires a MapTiler key; none is provisioned. |
| Performance measurements (SC-001/009) | Need a running API + storage + device; not measurable here. |
| Visual screenshots for two platforms | Need a running app on device/simulator with backend; the simulator cannot reach an unconfigured API. |

## Local Supabase stack (verified)

The pinned CLI (`supabase@2.122.0`, dev dependency) runs the stack from
`supabase/config.toml`. Docker Desktop's VM disk is only 8 GiB on this machine,
so the heavy optional services are excluded:

```sh
SUPABASE_START_ARGS="-x studio,imgproxy,realtime,edge-runtime,logflare,vector,supavisor" make services-up
```

`make db-reset` applied all five migrations and the seed; `make fixtures`
inserted Alice/Bob, the shared space, three photos and matching deletion jobs.
The stack runs at `http://192.168.126.46:54321` (Studio/Mailpit are not started).

Two fixes were needed to accept real Supabase sessions:

- Local GoTrue issues **ES256** access tokens (asymmetric keys), while the API
  verifier only knew HS256/RS256. `apps/api/lib/src/auth/jwt_verifier.dart` now
  verifies ES256 against the JWKS document with `pointycastle`; HS256 remains
  for the fixture tokens.
- GoTrue's issuer is `http://127.0.0.1:54321/auth/v1` even when clients use the
  LAN address, so `.env` pins `JWT_ISSUER` to that claim while
  `API_PUBLIC_BASE_URL`/`SUPABASE_URL` stay on the LAN address.

Verified against the running stack: Supabase sign-in (password grant and email OTP via Mailpit, both ES256),
`GET /v1/spaces`, space creation, the full publish attempt (begin → upload →
complete, including re-encode and thumbnail), timeline reads, and media bytes
(`200`, JPEG 960×720, 20,317 bytes). `make format-check`, `make analyze` and
`make test` all pass afterwards.

## Debug APK

Built to `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`
(191,517,680 bytes, SHA-256 `40369c802331cc66…`), signed with the locally
generated debug key at `.tools/debug.keystore` (gitignored). It is a debug
artifact; it is **not** a release AAB and must not be presented as store-ready.
`apksigner verify -v` reports APK Signature Scheme v2: true (debug key).
The debug build points at the Mac's LAN address (`http://192.168.126.46:8080`,
Supabase `http://192.168.126.46:54321`) by default; `strings` on
`kernel_blob.bin` confirms the LAN address and the local anon key are embedded
(the build ran through `make apk-debug`, which forwards `.env` values as
`--dart-define`s).

### Android toolchain used for this build

The build is self-contained in `.tools/` because the machine-wide SDK could not
be modified:

- SDK root: `.tools/android-sdk` (platforms `android-34`, `android-35`,
  `android-36`; build-tools `36.1.0`, plus a `36.0.0` copy required by some
  plugin modules).
- NDK: `.tools/downloads/ndk/android-ndk-r28c` (28.2.13676358), CMake 3.22.1.
- `apps/mobile/android/local.properties` (gitignored) points at those paths via
  `sdk.dir`, `workspace.ndk.dir` and `workspace.debug.keystore`.
- `apps/mobile/android/build.gradle.kts` pins every Android module to the
  installed build-tools revision and NDK, and applies the Kotlin plugin to
  `workmanager_android` (it skips the plugin on AGP 9, while the Flutter
  template disables built-in Kotlin). Java compile target for that module is
  aligned to the Kotlin default (21).
- `GRADLE_USER_HOME` must live inside the workspace when `$HOME` is not
  writable.

## Honest status

- Setup/foundational code, API, client and mobile UI compile and pass unit and
  widget tests.
- All database, storage, migration, realtime-sharing and device behaviours are
  implemented but **unverified**; the Supabase-dependent checks above must be
  run in an environment with the CLI, database and devices before this feature
  can be called ready.
