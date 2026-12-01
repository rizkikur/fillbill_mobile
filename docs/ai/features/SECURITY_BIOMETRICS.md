# Feature: Security & Biometrics — FillBill Mobile

## 1. Overview & Services
- **Biometric Wrapper**: `BiometricService` (`lib/core/security/biometric_service.dart`)
- **Secure Storage**: `SecureStorageService` (`lib/core/security/secure_storage_service.dart`)
- **PIN Screen**: `PinScreen` (`lib/features/auth/presentation/screens/pin_screen.dart`)

## 2. Multi-Tier Security
1. **App Unlock**: Biometrics (TouchID, FaceID) with fallback to 6-digit security PIN.
2. **Transaction Authorization**: Any financial debit (PPOB purchase, transfer, withdrawal) triggers a modal 6-digit PIN input.
3. **Web Fallback**: Web platforms safely bypass hardware biometrics (`kIsWeb` check) and fallback to standard PIN verification.
