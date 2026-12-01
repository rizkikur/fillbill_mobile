# Architecture Decision Records (ADRs) — FillBill Mobile

## ADR-001: Adoption of Riverpod 2.x for State Management
- **Status**: Accepted
- **Context**: The app requires robust, compile-time safe state management with minimal boilerplate, straightforward dependency injection, and easy testability without BuildContext dependency.
- **Decision**: Adopt `flutter_riverpod` (v2.6.1) with `StateNotifier` and `Provider`.
- **Consequences**: No ServiceLocator (`GetIt`) needed. State is immutable and testable via `ProviderContainer`.

## ADR-002: GoRouter with Stateful Navigation Shell
- **Status**: Accepted
- **Context**: The app features a persistent 4-tab bottom navigation (Home, History, Wallet, Profile) with a central floating action button. Tab states must be preserved across navigation.
- **Decision**: Implement `go_router` (v14.6.3) using `StatefulShellRoute.indexedStack`.
- **Consequences**: Fast tab switching with preserved scroll position and widget state.

## ADR-003: Per-Intent Idempotency for Financial Mutations
- **Status**: Accepted
- **Context**: Financial transactions and PPOB purchases are vulnerable to network flakes that trigger multiple accidental charges if users retry.
- **Decision**: Purchase and top-up repositories create and retain one UUIDv4 `Idempotency-Key` for each unresolved financial intent. The interceptor supplies a fallback key only for transaction/top-up POST requests when a repository did not provide one.
- **Consequences**: Recovery and explicit retries use the original key and payload. The backend must enforce the key; this does not claim that every mutation is idempotent.

## ADR-004: Dual-Mode Network Execution (Mockup vs Live)
- **Status**: Accepted
- **Context**: Stakeholder demos and offline development frequently occur without live sandbox gateways.
- **Decision**: Use the persisted toggle as the single runtime mode in Debug builds only. In mock mode, Dio resolves supported fixtures locally or rejects unsupported requests. When the toggle is off, requests go to the configured Laravel API and API errors are propagated. Profile/Release clears the saved mock preference and cannot enable mock mode.
- **Consequences**: Demo fixtures cannot initiate real payments. A mode change during PIN authorization cancels the payment attempt. Live request and response bodies are excluded from Dio logs.

## ADR-005: Fail-Closed Production Network and Android Release Configuration
- **Status**: Accepted
- **Context**: The production HTTPS endpoint and final Play Store identity are not yet provisioned. A stale URL, development package ID, unsigned bundle, or HTTP transport must not silently become a public release.
- **Decision**: Profile/Release selects production configuration and requires an HTTPS `API_BASE_URL` ending in `/api/v1`. Android HTTP cleartext is enabled only in the Debug manifest. Gradle rejects release tasks unless the final application ID, HTTPS API URL, and complete signing configuration are supplied.
- **Consequences**: Local HTTP testing remains in Debug. Public release remains blocked until the endpoint, package ID, and upload key are provisioned and reviewed.


## Payment recovery after a lost response
Flutter securely stores one unresolved purchase per backend and authenticated
account before sending its payment request. The saved data includes the original
payment payload and idempotency key. PIN and authorization tokens are excluded. Android encrypts the record with a device keystore key, synchronizes the atomic file before submission, and keeps it out of device backup.
Home and History show an entry to reopen the saved receipt after a restart.

Opening the saved receipt checks Laravel for the matching transaction. A lookup
that confirms the attempt is still absent allows an explicit retry with a fresh
PIN and the original payload and key. An incomplete status check preserves the
attempt. A confirmed transaction can be followed in ordinary transaction history.
Laravel checks permanent transaction records when a temporary idempotency record
has already been cleaned up. Deploy the recovery endpoint before the updated app.
