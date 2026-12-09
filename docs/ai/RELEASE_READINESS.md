# FillBill Release Readiness

**Status as of 2026-12-01: not ready for public production release.** Local development and internal QA can continue against Laravel. This page tracks confirmed blockers separately from work that requires the production endpoint, deployment, or a physical Android device.

## Latest local verification (2026-12-01)

- Laravel: `vendor/bin/phpunit --fail-on-risky` passed **425 tests and 5,123 assertions** using PHPUnit's in-memory SQLite configuration.
- Flutter/Dart static analysis: **0 errors, 0 warnings, 357 info-level lint findings**. The Flutter CLI command remained blocked by the active Antigravity Flutter process; the Dart SDK analyzer completed directly.
- Flutter widget/unit test suite: pending. Re-run after Antigravity finishes to avoid competing for the Flutter SDK lock or testing while V2 files are changing.
- Physical Android device verification: deferred until a USB device is available.

## Current release gates

| Gate | Status | Evidence / next action |
| --- | --- | --- |
| Production HTTPS API URL | Open | No production HTTPS endpoint is provisioned yet. The Flutter release config now rejects a missing/non-HTTPS `API_BASE_URL`; the old `.com` and `.id` URLs are not treated as confirmed. Continue local work in Debug. |
| Android package identity | Open | Choose the final unique `FILLBILL_ANDROID_APPLICATION_ID` before first Play publication. Release builds reject the development template `com.xymetri.fillbill_mobile`. Once published, updates must keep the same package ID. |
| Android upload signing | Open | Create/store an upload keystore securely and provide all four `FILLBILL_ANDROID_*` signing variables in a protected release environment. Release builds reject missing values. Never commit the keystore or passwords. |
| Mock isolation | Implemented | Mock mode and the Profile switch are Debug-only. Stored mock preference is cleared outside Debug. Profile/Release runs use production configuration and live networking. |
| Cleartext networking | Implemented | HTTP cleartext permission was moved from the main Android manifest to `src/debug/AndroidManifest.xml`; Profile/Release require HTTPS. |
| Laravel staging acceptance | Open | Follow the backend `docs/STAGING.md`; verify PostgreSQL/Redis, TLS, OTP and supplier credentials, queue workers, scheduler, callback signatures, retries, refunds, and backup/restore. Existing local checks do not prove deployed behavior. |
| Physical Android acceptance | Deferred | Run the device matrix when a USB device is available: local API reachability, offline before/during submit, process kill/restart, pending payment recovery, duplicate taps, expired PIN/session, and top-up return/late confirmation. |
| Monitoring and incident response | Open | Confirm alert delivery for queue backlog/failures, failed supplier health, OTP/payment gateway outages, and unresolved transaction age. Document on-call ownership and manual reconciliation steps. |
| Documentation/API contract | Updated in this pass | `API_REFERENCE.md`, `APP_FLOW.md`, `ENVIRONMENT.md`, and `KNOWN_ISSUES.md` now reflect current endpoint and release behavior. Keep them updated with future contract changes. |

## Local Android development

- Use Debug (`flutter run --debug -t lib/main.dart`) while Laravel runs locally. Emulator defaults to `http://10.0.2.2:8000/api/v1`.
- The global Mockup switch appears in Profile in Debug only. With it off, the Dio request uses Laravel; supported mock fixtures are not used as a fallback.
- Physical USB networking is intentionally not part of this stage. Configure and test it later on the actual device.

## Android package ID and signing, in plain terms

The package ID is Android's permanent identity for the app in the Play Store. It is commonly written in reverse-domain form, for example `id.company.product`, but must be unique and must belong to the publisher's naming scheme. Do not choose a sample value blindly. Before the first public release, pick the final ID and keep it for every update.

The upload keystore proves that future app updates come from the same publisher. Keep a protected backup and credentials outside source control. If the key is lost, update publishing and recovery options depend on the Play App Signing setup, so create and safeguard it before publication.

## Release build contract

When the endpoint, package ID, and upload key are ready, configure these environment variables in a protected release terminal/CI environment:

```text
FILLBILL_API_BASE_URL=https://<confirmed-host>/api/v1
FILLBILL_ANDROID_APPLICATION_ID=<final.unique.package.id>
FILLBILL_ANDROID_KEYSTORE=<protected-keystore-path>
FILLBILL_ANDROID_STORE_PASSWORD=<secret>
FILLBILL_ANDROID_KEY_ALIAS=<alias>
FILLBILL_ANDROID_KEY_PASSWORD=<secret>
```

Pass the same API URL to Dart:

```powershell
flutter build appbundle --release --dart-define="API_BASE_URL=$env:FILLBILL_API_BASE_URL"
```

Do not run this release build until the HTTPS endpoint and final app identity have been confirmed. Use `ENVIRONMENT.md` for complete local and release instructions.

## Backend readiness reference

The Laravel audit and deployment acceptance procedure live in the companion repository:

- `laravel-project/docs/ai/PRODUCTION_REVIEW.md`
- `laravel-project/docs/STAGING.md`
- `laravel-project/docs/ai/SECURITY_RULES.md`

The current evidence includes local tests and PostgreSQL concurrency scenarios. Public production readiness still depends on completing the staging and operational checks above.
