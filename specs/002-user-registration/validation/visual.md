# Visual evidence

Date: 2026-11-12.

## Implemented

- `login_screen.dart` gains a "Create an account" entry that pushes
  `RegisterScreen`.
- `register_screen.dart`: four fields (email, display name, password, confirm),
  per-field messages that appear on blur or submit and never on a pristine
  form, first-error focus, two independent visibility toggles that keep their
  text, helper text describing the 2–30 character and 15-character/72-byte
  rules, a full-width primary button, and an "I already have an account"
  escape.
- `registration_verify_screen.dart`: six-digit code field with digits-only
  input, resend with cooldown, "Edit details" that returns to the form, and a
  "Finish setting up my account" retry while the profile is still recovering.
- All colours, spacing and radii come from `design_system`
  (`GalleryColors`, `GallerySpacing`, `GalleryRadii`).

## Render evidence

The registration surfaces are rendered by golden tests that run in this
environment:

- Test: `apps/mobile/test/golden/registration_screens_golden_test.dart`
- Command: `flutter test test/golden/` (5 tests, all passing)
- Output: `screenshots/` in this directory, copied from
  `apps/mobile/test/golden/goldens/`.

| File | Surface | Size |
| --- | --- | --- |
| `screenshots/register_pristine.png` | empty form, no error text yet | 390×844 |
| `screenshots/register_errors.png` | after submit, every field flagged, first field focused | 390×844 |
| `screenshots/register_filled.png` | filled with `Nova 🧑‍🚀 the Explorer` | 390×844 |
| `screenshots/registration_verify.png` | confirmation screen with the address restored | 390×844 |
| `screenshots/register_text_scale_200.png` | form at 200% text scale | 390×844 |

The goldens load the Roboto and Material Icons files from the pinned Flutter
SDK so text and icons render as real glyphs instead of the test stub font; on a
host without those files the tests skip rather than record placeholder boxes.

Two defects were found and fixed while producing this evidence:

1. `RegistrationVerifyScreen` overflowed horizontally by 116 px at 390 dp
   because the resend/edit row used `Row` + `Spacer`. It is now a `Wrap`, so the
   buttons stack instead of clipping at large text scales.
2. Helper text on the form truncated to an ellipsis at 200% text scale
   (`helperMaxLines: 2`); it now allows three lines.

## Not covered here

- Device screenshots on iOS and Android: no simulator, emulator or physical
  device is attached (`flutter devices` lists none), so the golden renders stand
  in for pixel checks but not for platform chrome, keyboard insets or safe
  areas.
- Screen-reader walkthrough (VoiceOver/TalkBack): needs a device. The widget
  tree does declare `Semantics` labels per field, `obscured` for the password
  toggles, and a live region for the error banner, which the widget tests
  exercise structurally.
- Real secret values never appear in any screenshot: every value used above is
  synthetic.
