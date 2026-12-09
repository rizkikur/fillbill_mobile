# AI Context — FillBill Mobile

## 1. Project Overview
FillBill Mobile is a digital financial services & PPOB (Payment Point Online Bank) Flutter application designed for high-performance prepaid top-ups (cellular credit, data packages, PLN tokens, e-wallet, game vouchers) and postpaid bill payments (PLN, PDAM, BPJS). It features dual-mode operation (Live REST API vs. Offline Mockup), biometric authentication, PIN security, transaction receipts with sharing, and automated idempotent requests.

- **Target App Directory**: `fillbill_mobile/`
- **Companion Backend**: `laravel-project/` (Laravel REST API)
- **Primary Language**: Dart 3.x (Flutter SDK >= 3.12.0)
- **Primary Architecture**: Clean Architecture with Feature-First modularization.

## 2. Tech Stack & Dependencies
| Technology | Package / Version | Purpose |
| :--- | :--- | :--- |
| **Framework** | Flutter (SDK `>=3.12.0 <4.0.0`) | Cross-platform UI toolkit |
| **State Management** | `flutter_riverpod: ^2.6.1` | Reactive dependency injection & state management |
| **Navigation** | `go_router: ^14.6.3` | Declarative routing with stateful nested shell tabs |
| **HTTP Client** | `dio: ^5.7.0` | REST API networking with interceptors |
| **Secure Storage** | `flutter_secure_storage: ^9.2.4` | Hardware-backed encrypted key-value store (Tokens, PIN) |
| **Biometrics** | `local_auth: ^2.3.0` | TouchID / FaceID biometric verification |
| **Styling** | `google_fonts: ^6.2.1` | Brand-configurable typography; default is Plus Jakarta Sans |
| **UUID Generator** | `uuid: ^4.5.1` | Idempotency key generation for financial mutations |
| **In-App Web** | `webview_flutter: ^4.14.1` | In-app browser for external web flows |

## 3. Entry Points & Environments
- **Production Entry Point**: `lib/main.dart` — Initializes widgets binding, secures portrait orientation, sets system UI overlay style, and runs `ProviderScope(child: FillBillApp())`.
- **Development Entry Point**: `lib/main_dev.dart` — Bootstraps environment with development flags and dev API configurations.
- **Root Application Widget**: `lib/app/app.dart` (`FillBillApp`) — ConsumerWidget listening to theme and routing configurations.

## 4. Key Directories
```text
fillbill_mobile/
├── lib/
│   ├── app/                 # Root widget (app.dart), router (router.dart), navigation shell
│   ├── core/
│   │   ├── config/          # App and brand constants (app_config.dart, brand_config.dart)
│   │   ├── constants/       # API endpoints, asset paths, storage keys
│   │   ├── network/         # Dio client, auth interceptor, idempotency, mock interceptor
│   │   ├── security/        # Biometric service, secure storage service
│   │   ├── theme/           # App colors, themes, typography
│   │   └── widgets/         # Shared UI components (buttons, text fields, cards, sheets)
│   └── features/
│       ├── auth/            # Login, register, OTP, PIN, forgot password
│       ├── home/            # Dashboard, banners, service shortcuts, balance card
│       ├── products/        # PPOB products (PLN, Pulsa, Data, E-Money, Games, Bills)
│       ├── transactions/    # Transaction history, detail, receipt sharing
│       ├── wallet/          # Balance, topup, withdrawal, transfer
│       ├── profile/         # User profile, settings, security settings
│       ├── notifications/   # In-app notifications
│       └── splash/          # Splash screen & onboarding check
├── test/                    # Unit, widget, and notifier tests
└── docs/ai/                 # AI Knowledge Base & Technical Documentation
```

## 5. Architectural & Design Patterns
- **Feature-First Pattern**: Code is grouped by domain feature under `lib/features/<feature>/` divided into:
  - `data/`: Repositories, DTOs, data sources, and interceptors.
  - `domain/`: Pure business entities and contracts.
  - `presentation/`: Riverpod notifiers, screens, widgets, and state objects.
- **Idempotent Financial Mutations**: Purchase and top-up repositories create and retain a UUID key per unresolved intent and send `Idempotency-Key`. The interceptor is a fallback for transaction/top-up POSTs, not a blanket rule for every mutation. See `docs/ai/API_REFERENCE.md`.
- **Environment and Mock Boundary**: Debug uses the local development API and may enable the global mock mode. Profile/Release uses production configuration; mock preferences are cleared and mock mode is unavailable. Production requires an explicit HTTPS `API_BASE_URL`; there is no confirmed production URL yet.
- **Saved Favorites API**: Laravel exposes authenticated, per-user favorite-number CRUD at `/api/v1/favorites`. Flutter exposes management by service in Profile → Nomor Favorit. Top Up E-Wallet also lets users select a saved destination. See `docs/ai/API_REFERENCE.md`.
- **Stateful Navigation Shell**: Bottom navigation tabs (Home, History, Wallet, Profile) run inside `StatefulShellRoute.indexedStack` with a custom floating quick-action button triggering `QuickTopUpSheet`. The navigation bar has a 56 dp center scoop under the button.
- **UI Versioning**: Keep V1 and V2 as presentation variants over the same feature logic, providers, repositories, and API contracts. The Laravel admin dashboard pilot uses `/office/dashboard?ui=v2`; see `docs/ai/UI_V2_MIGRATION_MAP.md` before extending either UI.

## 6. Critical Business Rules
1. **Phone Number Formatting**: Indonesian phone numbers normalized to standard MSISDN or local `08xxx` / `+628xxx`.
2. **PLN Inquiry & Meter Validation**:
   - Token Prepaid: Meter/ID Pelanggan must be 11-12 digits. Inquiry returns customer name, tariff, and power limit.
   - Postpaid PLN: Inquiry checks outstanding bills and admin fee.
3. **Wallet Balance Deduction**: Client-side sanity checks ensure `balance >= product.price + adminFee` before triggering transaction notifier.
4. **PIN Protection**: High-value transactions and wallet withdrawals require a 6-digit PIN verified against encrypted storage or backend hash.
5. **Serial Number vs. Ref ID**: In transaction receipts, the electricity prepaid token pin must strictly display the `serial_number` field, while backend audit tracking uses `ref_id`.

## 7. Documentation Routing Table
| For In-Depth Information On... | Read Documentation File |
| :--- | :--- |
| High-level scope, roles, goals | `docs/ai/PROJECT_OVERVIEW.md` |
| System architecture & layer diagram | `docs/ai/ARCHITECTURE.md` |
| Comprehensive source file index & symbols | `docs/ai/CODE_MAP.md` |
| Complete user & background workflows | `docs/ai/APP_FLOW.md` |
| REST endpoints, contracts & errors | `docs/ai/API_REFERENCE.md` |
| Data entities, DTOs & JSON mapping | `docs/ai/DATA_MODELS.md` |
| Riverpod providers, lifecycle & state | `docs/ai/STATE_MANAGEMENT.md` |
| Code formatting, naming, patterns | `docs/ai/CODING_CONVENTIONS.md` |
| Flutter SDK, dependencies & build | `docs/ai/ENVIRONMENT.md` |
| Unit & widget testing guide | `docs/ai/TESTING_GUIDE.md` |
| Known bugs, issues & technical debt | `docs/ai/KNOWN_ISSUES.md` |
| Architecture Decision Records (ADR) | `docs/ai/DECISIONS.md` |
| Audit metrics & file coverage | `docs/ai/AUDIT_COVERAGE.md` |
| Individual feature specs & flows | `docs/ai/features/INDEX.md` |
| Stitch UI inventory and V1/V2 migration map | `docs/ai/UI_V2_MIGRATION_MAP.md` |
| Mobile and backend release gates | `docs/ai/RELEASE_READINESS.md` |
