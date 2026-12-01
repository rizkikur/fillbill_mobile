# Environment & Configuration Guide — FillBill Mobile

This document outlines the environment configuration, build configurations, and development execution workflows.

## 1. SDK & Runtime Constraints
- **Flutter SDK**: `>=3.12.0 <4.0.0`
- **Dart SDK**: Compatible with Flutter SDK 3.x
- **Target OS**: Android (API level 21+), iOS (iOS 13.0+), Web preview.

## 2. Dependencies Summary (`pubspec.yaml`)
- `flutter_riverpod: ^2.6.1` — Reactive state container.
- `go_router: ^14.6.3` — Declarative routing and deep links.
- `dio: ^5.7.0` — HTTP networking with interceptor pipeline.
- `flutter_secure_storage: ^9.2.4` — Keychain / Keystore hardware encryption.
- `local_auth: ^2.3.0` — Fingerprint, Touch ID, Face ID biometric scanner.
- `uuid: ^4.5.1` — Universally Unique Identifiers for idempotency.
- `google_fonts: ^6.2.1` — Brand-configurable font loading (default: Plus Jakarta Sans).
- `webview_flutter: ^4.14.1` — In-app web viewer.
- `intl: ^0.19.0` — Date and currency localization.

## 3. Development Commands

### 3.1 Install Dependencies
```bash
flutter pub get
```

### 3.2 Local and QA Runs
- `lib/main.dart` uses the development API in Debug and the production configuration in Profile/Release.
- **Android emulator, Laravel running on the same computer**:
  ```bash
  flutter run --debug -t lib/main.dart
  ```
- **Explicit development entry point**:
  ```bash
  flutter run --debug -t lib/main_dev.dart
  ```
- Debug builds may use the global Mockup switch. When it is off, requests go to the configured Laravel API. The persisted mock preference is cleared and the switch is hidden in Profile/Release builds.
- Android allows HTTP cleartext only in the Debug manifest for local development. Profile/Release builds require HTTPS.
- The default development API is `http://10.0.2.2:8000/api/v1` on Android Emulator, `http://localhost:8000/api/v1` on Web, and `http://127.0.0.1:8000/api/v1` on other desktop targets. A physical USB device is not covered by this emulator address; configure its local route when doing device testing.
- **Web Preview**:
  ```bash
  flutter run --debug -d chrome -t lib/main.dart
  ```

### 3.3 Running Analysis & Tests
- **Static Analysis**:
  ```bash
  flutter analyze
  ```
- **Unit and Widget Tests**:
  ```bash
  flutter test
  ```


## Android production release

Production release is intentionally blocked until all of these values are configured:

- `FILLBILL_API_BASE_URL`: the final HTTPS Laravel API base URL, including `/api/v1`.
- `API_BASE_URL`: pass the same URL to Flutter using `--dart-define`.
- `FILLBILL_ANDROID_APPLICATION_ID`: the final, unique Android package ID. This is the Play Store identity; choose it before the first public release because future updates must keep the same ID.
- `FILLBILL_ANDROID_KEYSTORE`, `FILLBILL_ANDROID_STORE_PASSWORD`, `FILLBILL_ANDROID_KEY_ALIAS`, and `FILLBILL_ANDROID_KEY_PASSWORD`: the release signing key and credentials.

The current `com.xymetri.fillbill_mobile` ID is a development template. Release builds fail if it is used or if signing/API configuration is incomplete. Do not commit the keystore or passwords.

After the production HTTPS endpoint, package ID, and upload key have been approved, set the variables in a protected release environment and build with:

```powershell
flutter build appbundle --release --dart-define="API_BASE_URL=$env:FILLBILL_API_BASE_URL"
```

Those production values do not exist yet. Use Debug with the local Laravel backend until HTTPS and release credentials are ready; do not attempt a public release bundle before then.
