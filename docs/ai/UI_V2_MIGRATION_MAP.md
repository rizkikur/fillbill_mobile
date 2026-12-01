# Stitch UI Inventory and V1/V2 Migration Map

## Design source

The Stitch project **Fill Bill PPOB Mobile App** contains 121 screens: 80 mobile and 41 desktop. It combines customer app flows and admin screens, with some screens representing alternate themes or transaction states rather than separate versions. Treat Stitch as a design reference; verify each screen against the existing product flow before implementation.

The shared visual direction is a light `#F8FAFC` surface, slate text, teal `#0F766E`, amber `#F59E0B` for attention, Inter typography, and an 8 px spacing rhythm. Flutter V1 currently uses its own navy/emerald palette and Plus Jakarta Sans. Keep V2 tokens scoped to V2 so existing screens do not change globally.

## Existing flow boundaries

| Area | Current implementation | V2 rule |
| --- | --- | --- |
| Flutter navigation | `lib/app/router.dart`, `MainNavShell` | Keep existing routes and tab state; switch presentation at the screen/widget layer. |
| Authentication | Auth feature notifiers, repositories, secure storage | Preserve OTP, PIN setup, session validation, and back-navigation behavior. |
| PPOB inquiry and payment | Product screens, `TransactionNotifier`, transaction repository | Preserve inquiry contracts, PIN challenge/verification, `X-Pin-Token`, idempotency, uncertain-outcome recovery, and receipt polling. |
| Laravel admin dashboard | `AdminDashboardController`, `AdminDashboardService`, dashboard routes and middleware | The V2 dashboard shares controller data, polling/SSE endpoints, permissions, and route. V1 remains the default. |

## Stitch screens mapped to current flows

| Stitch screen group | Existing Flutter route or Laravel area | Notes |
| --- | --- | --- |
| Splash, onboarding, phone, OTP, PIN | `/splash`, `/onboarding`, `/auth/phone`, `/auth/otp`, `/auth/pin-setup` | Preserve current authentication transitions. |
| Home and service shortcuts | `/home` | Home shell and service navigation already exist. |
| Pulsa/data, PLN, bill, e-money, game | `/transaction/prepaid`, `/transaction/pln`, `/transaction/bill`, `/transaction/emoney`, `/transaction/game` | Keep existing inquiry and checkout logic. |
| Receipt, history, wallet/top-up, profile | `/receipt`, `/transactions`, `/wallet`, `/profile` | Keep transaction recovery and wallet status flows. |
| Favorite numbers | No Flutter feature/route yet; Laravel API `/api/v1/favorites` exists | Build as a feature with repository and service-scoped UI; do not use hardcoded entries as persisted favorites. |
| Admin dashboard | `/office/dashboard` | Preview the first V2 pilot at `/office/dashboard?ui=v2`; no controller or route change. |
| Admin transactions, users, products, providers, finance, audit, traffic | Existing named admin routes in `routes/admin.php` | Migrate menu areas incrementally, preserving each route's middleware and authorization. |
| Admin promotions/cashback | No corresponding admin route found | Design reference only until the product/API flow exists. |

## Dashboard V2 data contract

The dashboard uses only values already supplied by the admin dashboard controller and service: today's transaction count and GMV, role-authorized gross profit, success rate, pending transactions, pending top-ups where authorized, provider health, and the existing hourly trend. Do not add provider deposit balances, top services, or other Stitch metrics unless a backend contract is implemented first.

## Versioning approach

- Keep V1 as the default while V2 is previewed and reviewed.
- Share domain logic, state management, repositories, API contracts, authorization, and transaction lifecycle.
- Put V2 styling and composition in V2-specific layouts/components. Avoid global theme changes that silently restyle V1.
- Migrate one bounded flow at a time. Compare its screen states and navigation against this map before moving to the next flow.
- Do not duplicate controllers or payment logic to obtain a second UI.

## Current pilot status

Laravel admin dashboard V2 is a presentation-only preview at `/office/dashboard?ui=v2`. The original dashboard remains available at `/office/dashboard` and retains its existing metrics endpoints, live updates, and provider/pending queues. Other admin pages and the Flutter UI have not yet been migrated to V2.
