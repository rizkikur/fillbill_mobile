# Changelog — FillBill Mobile Knowledge Base

All notable changes and documentation updates for the FillBill Mobile project knowledge base are recorded here.

## Unreleased
### Changed
- Upgrade E-Wallet flow: run backend `inquireProduct` when continuing from Step 1 or tapping a Favorite/History item, display the verified customer name header above `<Wallet> • <number>`, use Stitch single-container nominal input with live inline validation, clear phone input when returning to Step 0 or switching wallets, and defer/cache e-wallet catalog fetches until a wallet is chosen.
- Format Indonesian mobile phone inputs (`0812-3456-7890`) in Pulsa, Paket Data, E-Wallet, and phone Favorites via `IndonesianPhoneDashInputFormatter` (normalizing `+62`/`62`/`0062` prefixes while keeping clean digits for validation and API calls).
- Apply the 3-rule history/favorites UX across Pulsa/Paket Data (`QuickFavoriteChipsRow`) and E-Wallet (`EwalletFavoritesSection`), removing `Atur`/`Tambah Favorit` on E-Wallet and adding a 1-tap `Simpan ke Favorit` button on successful `ReceiptScreen` results.
- Keep `favoriteFeedProvider` and `activePromosProvider` cached in memory with `ref.keepAlive()` across in-session navigation.
- Connect live `NotificationsScreen` to `notificationFeedProvider` with account-scoped `NotificationLocalStore` (50-item cap) and incremental `after_id` sync against `/api/v1/notifications`.
- Use the same paginated favorite cards, loading placeholders, and centered empty state on the E-Wallet screen and in Profile.
- Label the e-wallet service as E-Wallet on Home and in the transaction screen.
- Load saved favorites in pages and display inline cards for loading, empty results, and retry.
- Match the Profile favorites list and add/edit form to the Fill Bill Stitch reference, including search, flat category chips, destination cards, and fixed bottom actions.
- Replace the Profile theme customization menu with Nomor Favorit, which manages saved destinations by service.
- Deepen the bottom navigation's center scoop from 26 dp to 56 dp and lower the quick top-up button by 12 dp.

### Added
- Add saved e-wallet destinations with per-account listing, selection, and management through the Laravel Favorites API.
- Use the Android and iOS system contact pickers to fill destination numbers for prepaid airtime, data packages, and e-wallet top-ups.
- Document Debug-only mock behavior, fail-closed HTTPS production API configuration, mandatory Android release identity/signing, and current cross-project release gates.
- Replace outdated auth, inquiry, transaction, recovery, top-up, and idempotency API notes with the current Flutter/Laravel contracts.
- Record the 2026-12-01 local release-readiness snapshot: Laravel 425 passing tests, Dart analysis without errors/warnings, and Flutter/device verification still pending.
- Record the Stitch screen inventory and UI V1/V2 migration boundaries for the Laravel admin and Flutter app.
- Document the Laravel authenticated favorites API (`/api/v1/favorites`), supported service slugs, request fields, duplicate behavior, and pagination.
- Clarify the live dashboard balance loading state, strengthen selected top-up channel feedback, and raise the quick top-up action above the bottom bar.
- Recover unresolved live top-ups across app restarts using account-scoped secure storage, the original idempotency key, and a home/top-up recovery card.
- Sanitize Indonesian mobile-number input, enforce the Laravel-compatible 9–13 digit range, and clarify that OTPs are backend-generated while the demo PIN is `123456`.
- Return from OTP verification to phone entry while preserving the number and clearing the incomplete OTP state.
- Document the Laravel DANA open-denomination sandbox fixture and test destinations.
- Document the Laravel BPJS sandbox SKU and its successful, rejected, and pending test numbers.

### Fixed
- Let the E-Wallet destination form scroll when the keyboard reduces the available height.
- Keep the service and provider dropdowns in the favorite form within the screen margins on narrow devices.
- Use the FillBill monogram across app and launcher icons, and match the Stitch Clean Logo splash layout with the FillBill navy and emerald palette.
- Remove quick-login fixtures and route completed onboarding through sign-in. Reopen Home only after validating a returning session.
- Keep OTP resends and failed verification on the current OTP step.
- Remove the redundant dashboard request on the first Home frame.
- Keep the Wallet balance and ledger visible by giving the inline Top Up button a finite minimum width under the app theme.
- Open PLN token confirmation immediately and load customer details in the sheet. Enable payment after a successful inquiry and offer retry on failure.
- Show serial numbers only for successful transactions and surface failure details and wallet guidance on failed receipts.
- Fix Android Gradle script compilation for debug builds by importing the Java types used by release validation.
- Limit startup preference and onboarding storage operations to two seconds. A failed cold-start onboarding read opens sign-in, and an unavailable saved token is treated as an unauthenticated session.
- Keep sample inbox messages and payment notifications in Debug demo mode. Live inbox tabs now display availability information.
- Keep the app-wide Mockup switch in Profile and remove the mode banner from both PLN tabs.
- Prevent a second live top-up from being created while a different top-up remains unconfirmed; resolve the existing intent by status or idempotent replay.
- Restore unconfirmed receipt payments across restarts with account-scoped secure storage, a Laravel status lookup, and the original idempotency key.
- Use live e-wallet catalog SKUs and account inquiry, enforce open-amount limits on Laravel, and bind the quoted fee to the inquiry. Non-Debug builds select production configuration; the API endpoint must now be explicitly provisioned.
- Restore the Laravel Money import needed to execute open-denomination transactions.
- Bind PDAM and BPJS checkout to the selected catalog SKU and inquiry number, preserve the original bill amount, and display the total including the admin fee. Ignore stale inquiries and recheck expiry before payment.
- Resolve the PLN postpaid SKU from the Laravel catalog and retain it through inquiry and checkout, including the sandbox catalog. Preserve Laravel PIN error messages so expired challenges and incorrect PINs remain distinguishable.
- Send the original PLN postpaid inquiry amount, display the total including admin fee, reject stale or expired inquiry confirmations, and isolate the demo token catalog. PLN receipts now use the canonical 20-digit serial number.
- Reuse live top-up creation keys after ambiguous errors and confirm payment through Laravel before reporting a balance credit. Both top-up entry points use the same status flow.
- Keep one idempotency key per receipt payment and reuse it for explicit retries. Show uncertain submission outcomes separately and recover Laravel's original transaction from an idempotency replay.
- Debounce prepaid catalog queries and discard results from superseded inputs or modes.
- Isolated the demo API at the Dio request boundary. Turning demo off restores the configured live transport and invalidates the session, dashboard, wallet, and history state.
- Removed automatic tester login and offline auth success in live mode, blocked demo authorization from live payments, and disabled Dio body logging.

## [1.0.0] - 2026-11-27
### Added
- Created root `AGENTS.md` and `fillbill_mobile/AGENTS.md` guidelines for AI agents.
- Created `docs/ai/AI_CONTEXT.md` comprehensive context summary.
- Created `docs/ai/PROJECT_OVERVIEW.md` detailing value propositions and user roles.
- Created `docs/ai/ARCHITECTURE.md` documenting Clean Architecture and layer separation.
- Created `docs/ai/CODE_MAP.md` indexing all 75 Dart source files and symbols.
- Created `docs/ai/APP_FLOW.md` with Mermaid sequence and flowcharts.
- Created `docs/ai/API_REFERENCE.md` documenting REST endpoints and payload structures.
- Created `docs/ai/DATA_MODELS.md` documenting entities and DTOs.
- Created `docs/ai/STATE_MANAGEMENT.md` detailing Riverpod providers and notifiers.
- Created `docs/ai/CODING_CONVENTIONS.md` outlining naming and architectural standards.
- Created `docs/ai/ENVIRONMENT.md` with SDK and execution instructions.
- Created `docs/ai/TESTING_GUIDE.md` covering unit and widget test practices.
- Created `docs/ai/KNOWN_ISSUES.md` tracking verified fixes and technical debts.
- Created `docs/ai/DECISIONS.md` documenting key architecture decision records.
- Created `docs/ai/AUDIT_COVERAGE.md` providing repository metrics and verification data.
- Created feature-specific documentation in `docs/ai/features/`.
- Created custom AI agent skills in `.agents/skills/`.
