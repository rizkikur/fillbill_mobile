# Audit Coverage & Codebase Metrics — FillBill Mobile

This document tracks codebase metrics, file counts, and audit verification data for `fillbill_mobile`.

## 1. Codebase Metrics
- **Total Dart Source Files (`lib/`)**: 75 files
- **Total Test Files (`test/`)**: 26 files
- **Total Documentation Files (`docs/ai/`)**: 26 Markdown files
- **State Management Engine**: `flutter_riverpod: ^2.6.1`
- **Routing Engine**: `go_router: ^14.6.3`
- **Networking Library**: `dio: ^5.7.0`
- **Security Storage**: `flutter_secure_storage: ^9.2.4`

## 2. Directory Breakdown (`lib/`)
| Directory | File Count | Responsibility |
| :--- | :--- | :--- |
| `lib/app/` | 3 | Application initialization, router, and navigation shell |
| `lib/core/config/` | 2 | App and brand runtime configurations |
| `lib/core/constants/` | 4 | API routes, asset paths, storage keys |
| `lib/core/network/` | 6 | Dio client, auth/idempotency/mock interceptors, exceptions |
| `lib/core/security/` | 2 | Biometric auth and secure storage services |
| `lib/core/theme/` | 3 | Colors, typography, and theme definitions |
| `lib/core/utils/` | 4 | Formatters (currency, phone, date) and validators |
| `lib/core/widgets/` | 8 | Core shared reusable UI widgets |
| `lib/features/splash/` | 1 | Splash screen & session gateway |
| `lib/features/auth/` | 9 | Domain entities, repositories, notifiers, login/register/pin UI |
| `lib/features/home/` | 5 | Dashboard screen, banners, balance card, service grid |
| `lib/features/wallet/` | 6 | Wallet entity, repository, notifier, topup/transfer UI |
| `lib/features/products/`| 9 | Catalog, inquiry, and PPOB product screens (PLN, Pulsa, etc.) |
| `lib/features/transactions/`| 6 | Checkout notifier, history, details, and receipt UI |
| `lib/features/profile/` | 4 | Profile overview, settings, edit profile screens |
| `lib/features/notifications/`| 3 | Notifications notifier, screen, and list items |

## 3. Verification & Compliance
- **Credential Masking**: All documentation masks credentials, tokens, and real keys.
- **Architectural Conformance**: Strictly reflects the actual implementation in `fillbill_mobile`.
