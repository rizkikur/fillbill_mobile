# Application Flow — FillBill Mobile

This document describes the current Flutter routes and the live API flow. API paths are prefixed with `/api/v1`; see `API_REFERENCE.md` for contracts and `ENVIRONMENT.md` for local/release configuration.

## Startup and navigation

`lib/main.dart` selects the development configuration only in Debug. Profile/Release uses the production configuration, which now requires an explicitly configured HTTPS API URL. `lib/main_dev.dart` always selects the development configuration. Mock mode is available only in Debug. When disabled, requests use the configured Laravel API; live errors do not fall back to fixtures.

The router starts at `/splash`. New installs see `/onboarding`, then `/auth/phone`. For returning users, the splash waits for the saved session check and opens `/home` for a valid session or `/auth/phone` otherwise. Main tabs are `/home`, `/transactions`, `/wallet`, and `/profile`. PPOB routes are `/transaction/prepaid`, `/transaction/pln`, `/transaction/bill`, `/transaction/emoney`, and `/transaction/game`.

Startup keeps the configured mode if the demo preference cannot be restored. If the onboarding flag cannot be read within two seconds, the splash screen opens sign-in. Failed token reads leave the session unauthenticated.

## Authentication

```mermaid
flowchart TD
    Start([Open app]) --> Splash[/splash]
    Splash --> Onboard{Onboarding complete?}
    Onboard -- No --> Welcome[/onboarding]
    Welcome --> Phone
    Onboard -- Yes --> Session{Valid saved session?}
    Session -- Yes --> Home[/home]
    Session -- No --> Phone[/auth/phone]
    Phone --> Choice{Sign in or register?}
    Choice -- Sign in --> SendLoginOtp[POST /api/v1/auth/otp purpose=login]
    SendLoginOtp --> LoginOtp[/auth/otp]
    LoginOtp --> Login[POST /api/v1/auth/login with phone and code]
    Choice -- Register --> Register[POST /api/v1/auth/register]
    Register --> RegisterOtp[Laravel sends OTP during registration]
    RegisterOtp --> Verify[POST /api/v1/auth/verify-register]
    Login --> Token[Store bearer token securely]
    Verify --> Token
    Token --> Pin{PIN configured?}
    Pin -- No --> Setup[POST /api/v1/security/pin]
    Pin -- Yes --> Home
    Setup --> Home
```

Live OTPs are generated and verified by Laravel. Flutter mockup and the local Development sandbox use dedicated OTP fixtures. QA Routing generates a code through Laravel's configured OTP driver.

## PPOB inquiry and purchase

1. The user selects an active catalog SKU and enters a normalized customer number.
2. For bill services, Flutter sends `POST /api/v1/inquiry` with `sku_code` and `customer_number`, then shows the server quote and expiry for confirmation.
3. Before payment, Flutter requests a PIN challenge and verifies the entered PIN. The PIN itself is never sent with the purchase.
4. Flutter securely reserves the purchase preview and idempotency key, then sends `POST /api/v1/transactions` with `sku_code`, `customer_number`, optional `inquiry_id`/`amount`, `Idempotency-Key`, and `X-Pin-Token`.
5. Laravel creates a pending transaction and processes it through the supplier queue. A created response is not proof of success. The receipt/history flow refreshes the server status.
6. If the request outcome is unknown, Flutter preserves the original key and recovers the submitted transaction after restart. It must not create another purchase with a new key while that intent is unresolved.
7. The receipt shows a final result only after backend confirmation. For prepaid PLN, the token shown is `serial_number`; `ref_id` is an internal reference.

## Wallet top-up

```mermaid
sequenceDiagram
    actor User
    participant App as Top-up screen / QuickTopUpSheet
    participant Wallet as WalletNotifier
    participant API as Laravel API
    participant Gateway as Payment gateway
    User->>App: Choose amount and channel
    App->>Wallet: Start top-up
    Wallet->>Wallet: Save account-scoped intent and idempotency key
    Wallet->>API: POST /api/v1/wallet/topup
    API-->>Wallet: Top-up ID and payment instructions
    Wallet->>API: GET /api/v1/wallet/topup/{id}
    API-->>Wallet: Current status and payment URL
    opt Status pending with HTTPS URL
        Wallet->>Gateway: Open payment page
        User->>Gateway: Complete or cancel payment
    end
    Wallet->>API: Recheck status before reporting payment
    alt Backend confirms paid
        API-->>App: Paid
        App->>Wallet: Refresh balance and ledger
    else Pending, failed, expired, or unknown
        API-->>App: Show current non-success state and preserve recovery intent when applicable
    end
```

Top-up requests use the same original idempotency key for recovery. A wallet balance is refreshed only after Laravel confirms payment.

## Network interruption rules

- A timeout or lost connection after submit means **unknown**, not failed or successful.
- Restore unresolved purchase/top-up intents from secure storage, scoped to the account and API environment.
- Check status or recover using the original identifier/key before offering a new financial mutation.
- Show retry controls for safe reads. A payment retry must reuse the existing intent/key or require the backend to prove the previous intent was not created.
