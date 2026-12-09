# Feature: Authentication & Onboarding — FillBill Mobile

## 1. Overview & Business Flow
Manages user onboarding, identity verification, session persistence, and credential recovery.

- **Screens**:
  - `LoginScreen` (`lib/features/auth/presentation/screens/login_screen.dart`)
  - `RegisterScreen` (`lib/features/auth/presentation/screens/register_screen.dart`)
  - `OtpVerificationScreen` (`lib/features/auth/presentation/screens/otp_verification_screen.dart`)
  - `PinScreen` (`lib/features/auth/presentation/screens/pin_screen.dart`)
  - `ForgotPasswordScreen` (`lib/features/auth/presentation/screens/forgot_password_screen.dart`)
- **State Notifier**: `AuthNotifier` (`authNotifierProvider`)
- **Key Entity**: `UserEntity`

## 2. Security Rules
- Tokens are persisted in hardware-encrypted storage using `SecureStorageService`.
- Onboarding leads to phone sign-in. On subsequent launches, splash checks the saved session before opening Home.
- The splash uses the Stitch Clean Logo composition with the FillBill monogram, navy background, and emerald loading bar. The welcome and login screens use the corresponding mark for light surfaces.
- The sign-in form starts with an empty phone field. QA users sign in with an existing test account or register through the normal flow.

## 3. Phone Number and OTP Input
- The login field has a fixed `+62` prefix and accepts 9–13 national digits beginning with `8` (matching the Laravel mobile-number rule).
- Pasted `+62`, `62`, or domestic `0` prefixes are removed; non-digits are discarded and extra digits are limited to 13.
- In live mode, Laravel generates and verifies OTPs. Resending keeps the current login or registration purpose and restarts the cooldown after success.
- Going back from OTP verification returns to phone entry, retains the entered phone, clears the in-progress OTP/error, and stops the resend countdown.
