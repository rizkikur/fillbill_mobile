# Source Code Map — FillBill Mobile

The Flutter app currently has 80 Dart files under `lib/`. This is a curated index of current entry points and important flows, rather than a generated symbol inventory. Use `rg --files lib -g '*.dart'` for the complete current file list.

## App and shared infrastructure

| File | Responsibility |
| --- | --- |
| `lib/main.dart` | Debug selects local development config; Profile/Release selects production config. |
| `lib/main_dev.dart` | Explicit Debug entry point for local development. |
| `lib/app/app.dart` | Root Material app and provider/router wiring. |
| `lib/app/router.dart` | App routes, startup path, and four-tab shell routing. |
| `lib/app/main_nav_shell.dart` | Home, history, wallet, profile tabs and central quick action. |
| `lib/core/config/app_config.dart` | API base URL, environment, Debug-only mock gate, release HTTPS validation. |
| `lib/core/config/mockup_provider.dart` | Persisted Debug mock switch state. |
| `lib/core/network/dio_client.dart` | HTTP client, timeouts, auth/mock/idempotency interceptors, error mapping. |
| `lib/core/network/mock_interceptor.dart` | Local fixture responses; guarded by the app mock mode. |
| `lib/core/network/auth_interceptor.dart` | Bearer token attachment and unauthorized handling. |
| `lib/core/network/idempotency_interceptor.dart` | Fallback idempotency key for transaction/top-up POSTs. |
| `lib/core/constants/api_endpoints.dart` | API paths relative to the configured `/api/v1` base URL. |
| `lib/core/security/secure_storage_service.dart` | Tokens, preferences, and unresolved payment recovery storage. |
| `lib/core/config/brand_config.dart` | Brand identity, palette, and font family defaults. |

## Authentication

| File | Responsibility |
| --- | --- |
| `lib/features/auth/presentation/phone_input_screen.dart` | Phone entry and registration choice. |
| `lib/features/auth/presentation/otp_screen.dart` | OTP entry and verification UI. |
| `lib/features/auth/presentation/pin_setup_screen.dart` | Initial PIN setup. |
| `lib/features/auth/presentation/auth_notifier.dart` | Login/register OTP, session, and PIN setup state transitions. |
| `lib/features/auth/data/auth_repository.dart` | Authentication request orchestration and token persistence. |
| `lib/features/auth/data/auth_remote_data_source.dart` | Laravel auth request/response mapping. |

## Catalog, inquiry, and purchase

| File | Responsibility |
| --- | --- |
| `lib/features/products/data/product_remote_data_source.dart` | Catalog, operator prefix, home dashboard, and inquiry API calls. |
| `lib/features/products/data/product_repository.dart` | Product data access and Debug mock catalog behavior. |
| `lib/features/products/presentation/product_notifier.dart` | Catalog and selected-product state. |
| `lib/features/products/presentation/prepaid_transaction_screen.dart` | Pulsa and data purchase UI. |
| `lib/features/products/presentation/pln_transaction_screen.dart` | PLN token and postpaid electricity flow. |
| `lib/features/products/presentation/bill_transaction_screen.dart` | PDAM and BPJS inquiry/payment UI. |
| `lib/features/products/presentation/emoney_transaction_screen.dart` | E-money top-up UI. |
| `lib/features/products/presentation/game_voucher_screen.dart` | Game voucher UI. |
| `lib/features/transactions/presentation/transaction_notifier.dart` | PIN authorization, submission state, unknown outcome, and history state. |
| `lib/features/transactions/data/transaction_remote_data_source.dart` | PIN challenge, inquiry, payment, detail, and history API calls. |
| `lib/features/transactions/data/transaction_repository.dart` | Idempotency key and transaction lifecycle orchestration. |
| `lib/features/transactions/data/payment_recovery_store.dart` | Account/API-scoped unresolved purchase persistence and backend recovery. |
| `lib/features/transactions/presentation/receipt_screen.dart` | Receipt status, pending recovery, retry, and PLN serial display. |
| `lib/features/transactions/presentation/pending_payment_banner.dart` | Reopen an unresolved purchase from the app shell. |

## Wallet and top-up

| File | Responsibility |
| --- | --- |
| `lib/features/wallet/data/wallet_remote_data_source.dart` | Balance, channels, ledger, top-up create/status API calls. |
| `lib/features/wallet/data/wallet_repository.dart` | Wallet/top-up repository and pending intent handling. |
| `lib/features/wallet/data/topup_recovery_store.dart` | Account/API-scoped top-up intent persistence. |
| `lib/features/wallet/presentation/wallet_notifier.dart` | Wallet state, top-up creation, status and recovery. |
| `lib/features/wallet/presentation/topup_payment_flow.dart` | Shared top-up flow for full screen and quick action. |
| `lib/features/wallet/presentation/snap_webview_screen.dart` | HTTPS payment gateway WebView. |
| `lib/features/wallet/presentation/widgets/quick_topup_sheet.dart` | Quick top-up entry point. |
| `lib/features/wallet/presentation/widgets/pending_topup_banner.dart` | Resume an unresolved top-up. |

## Android release and transport policy

| File | Responsibility |
| --- | --- |
| `android/app/build.gradle.kts` | Release preflight for HTTPS API URL, final package ID, and signing key. |
| `android/app/src/main/AndroidManifest.xml` | Main Android app permissions and components; no general cleartext allowance. |
| `android/app/src/debug/AndroidManifest.xml` | Allows HTTP only for local Debug development. |
| `android/app/src/main/kotlin/com/xymetri/fillbill_mobile/PaymentRecoveryStorage.kt` | Android encrypted, durable payment recovery storage. |

## Documentation

- `docs/ai/API_REFERENCE.md`: current mobile/Laravel request paths and financial headers.
- `docs/ai/APP_FLOW.md`: authentication, PPOB payment, top-up, and recovery flows.
- `docs/ai/ENVIRONMENT.md`: local Debug and guarded Android release setup.
- `docs/ai/RELEASE_READINESS.md`: cross-project blockers and acceptance checklist.
