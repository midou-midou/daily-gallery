# Client/server validation evidence (US2)

Date: 2026-11-12.

## Shared data set

`contracts/registration/validation-cases.json` holds 28 email, 21 username and
14 password cases. Both languages load the same file:

- Dart: `packages/domain/test/registration_validation_test.dart` — `dart test`
  reports 85 passing cases.
- Go: `apps/api/internal/registration/validation_test.go` — `go test
  ./internal/registration/` passes, including
  `TestGraphemeBreakConformance` (parses
  `contracts/registration/unicode/data/GraphemeBreakTest.txt`, requires ≥500
  cases) and `TestUsernameKeepsThirtyFamilyEmoji`.
- HTTP: `apps/api/test/integration/registration_happy_path_test.go` sends the
  same rules through the real router and asserts the stable codes,
  `INVALID_REQUEST` for transport damage and zero Auth/profile side effects.
- Widget: `apps/mobile/test/screens/register_validation_test.dart` (9 tests)
  drives the form itself.

## Boundaries exercised

| Boundary | Case | Result |
| --- | --- | --- |
| ASCII password | 14 codepoints rejected, 15 accepted | pass in both |
| ASCII password bytes | 72 accepted, 73 `PASSWORD_TOO_LONG` | pass in both |
| Chinese password | 24 (`72` bytes) accepted, 25 (`75` bytes) rejected | pass in both |
| Emoji password | 15 (60 bytes) accepted, 19 (76 bytes) rejected | pass in both |
| Username clusters | 30 family emoji (210 codepoints) accepted, 31 rejected | pass in both |
| Username content | lone combining mark / ZWJ / non-RGI ZWJ / ZWNJ / ZWSP / BOM / U+202E rejected as `INVALID_USERNAME` | pass in both |
| Email shape | 254 accepted, 255 `EMAIL_TOO_LONG`; local 64/65; label 63/64; TLD ≥2 | pass in both |
| Trimming | NBSP trimmed; BOM not trimmed; passwords never trimmed | pass in both |

Error codes are identical across languages: `REQUIRED`, `INVALID_EMAIL`,
`EMAIL_TOO_LONG`, `USERNAME_LENGTH`, `INVALID_USERNAME`,
`PASSWORD_TOO_SHORT`, `PASSWORD_TOO_LONG`, `INVALID_PASSWORD`,
`PASSWORD_MISMATCH`. Content checks run before length checks for usernames, so
a lone mark reports `INVALID_USERNAME`, not `USERNAME_LENGTH`.

## UI behaviour

Implemented in `apps/mobile/lib/screens/register_screen.dart`: pristine fields
show no error, blur marks a field touched, submit touches all four and focuses
the first failing field, each field renders its own message, the two visibility
toggles are independent, and submission is disabled while a request is in
flight. Keyboard/next actions and autofill hints are wired.

Verified off-device: the 200% text-scale render
(`screenshots/register_text_scale_200.png`) shows the scrollable form with no
overflow and three-line helper text, and the widget tests cover blur, submit,
first-error focus, the 300 ms debounce, password/confirmation linkage, both
visibility toggles and autofill.

Written but not executed: `apps/mobile/integration_test/registration_validation_test.dart`
(on-device keyboard, text scale and paste behaviour). No simulator, emulator or
physical device is attached here (`flutter devices` lists none), so those three
scenarios and the screen-reader walkthrough remain unverified on hardware.
