# Project Overview — FillBill Mobile

## 1. Executive Summary
FillBill Mobile is a Flutter application for Indonesian PPOB purchases, postpaid bills, transaction history, and wallet top-ups. It uses Riverpod, the Laravel API, secure PIN authorization, account-scoped payment recovery, and a Debug-only local mock mode. Public production release remains blocked until the HTTPS API endpoint, Android package identity/signing, and staging acceptance are ready; see `RELEASE_READINESS.md`.

## 2. Core Value Propositions & Objectives
- **Duplicate-payment protection**: Purchase and top-up intents retain their idempotency key across ambiguous responses and app restarts. The backend enforces the key; this reduces duplicate requests but is not a blanket guarantee for every endpoint or external supplier.
- **Isolated local demo**: Debug builds can route requests to local mock fixtures. Turning mock mode off sends requests to the configured Laravel backend; live failures do not fall back to mock data. Profile/Release cannot enable mock mode.
- **Strict Data Verification**: Token and billing numbers undergo rigorous format validation and prerequisite server inquiry before transaction execution.
- **Security-First Architecture**: Hardware-backed credential encryption using `flutter_secure_storage` combined with TouchID/FaceID local authentication.

## 3. Supported User Roles & Permissions
- **Regular User (Consumer)**:
  - Can register with a phone number and optional email, then verify the backend OTP.
  - Can sign in with phone and backend OTP. PIN authorization is used for protected actions; biometrics are an optional device capability where supported.
  - Can top up personal wallet balance using virtual accounts, bank transfers, or QRIS.
  - Can purchase prepaid digital goods:
    - Cellular Airtime (Pulsa)
    - Mobile Data Bundles
    - PLN Electricity Prepaid Tokens
    - E-Money Top-ups (GoPay, OVO, DANA, ShopeePay, LinkAja)
    - Game Vouchers (Mobile Legends, Free Fire, PUBG, Genshin Impact)
  - Can pay postpaid utility bills:
    - PLN Postpaid Electricity
    - PDAM Municipal Water
    - BPJS Kesehatan Healthcare
    - Internet & Cable TV
  - Can inspect transaction history, view status transitions, download receipt images, and share receipts.
- **Internal QA / Developer**:
  - Runs a Debug build against the local Laravel API or enables the Debug-only mock switch for local fixture testing.

## 4. Application Scope & Boundary
- **In-Scope**:
  - Full client-side Flutter application for Android and iOS (and responsive Web preview).
  - State management, client-side caching, local storage, biometric auth, and UI presentation.
  - Network communication with Laravel API backend endpoints defined in `ApiEndpoints`.
  - In-app receipt rendering and export.
- **Out-of-Scope (Handled by Backend or External Providers)**:
  - Core payment gateway settlement (Midtrans, Xendit, etc.).
  - PPOB aggregator switching (Digiflazz, Mobilepulsa, etc.).
  - SMS OTP gateway dispatching.
  - Database persistence of ledger records.
