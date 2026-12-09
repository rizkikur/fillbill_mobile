# API Reference — FillBill Mobile

This reference follows the current Flutter request code and Laravel API contract. The Flutter base URL already includes `/api/v1`; paths below are relative to that base. See `ENVIRONMENT.md` for local and release configuration.

## Network and authentication

- Development defaults: Android Emulator `http://10.0.2.2:8000/api/v1`, Web `http://localhost:8000/api/v1`, other desktop targets `http://127.0.0.1:8000/api/v1`.
- The production URL is not configured yet. Release requires a valid HTTPS `API_BASE_URL`; do not use the old `.com` or `.id` examples as a live endpoint until the domain is provisioned and verified.
- Requests send `Accept: application/json` and `Content-Type: application/json`. Authenticated requests add `Authorization: Bearer <token>`.
- Financial mutations send `Idempotency-Key: <UUID>`; payment also sends `X-Pin-Token`. These are set by the transaction/top-up repositories. The general interceptor is only a fallback for transaction and top-up POST requests; it does not add a key to every mutation.
- Responses use Laravel's `{success, message, data}` envelope, with error codes on error responses.

## Authentication

| Method | Path | Use |
| --- | --- | --- |
| `POST` | `/auth/otp` | Request OTP with `{phone, purpose}` (`register` or `login`). |
| `POST` | `/auth/register` | Register with `{phone, name, email?}`. |
| `POST` | `/auth/verify-register` | Verify registration with `{phone, code}` and receive the session token. |
| `POST` | `/auth/login` | Verify login OTP with `{phone, code}` and receive the session token. |
| `GET` | `/auth/me` | Fetch the authenticated user's profile. |
| `POST` | `/auth/logout` | Revoke the current token. |
| `PUT` | `/auth/profile` | Update profile (see current Laravel validation contract). |
| `POST` | `/auth/fcm-token` | Register the push token. |

Login calls `/auth/otp` with `purpose=login`, then verifies through `/auth/login`. Registration calls `/auth/register` (Laravel initiates the registration OTP) and then `/auth/verify-register`. The OTP is generated and verified by Laravel. `123456` is a local mock credential only; it is not a production OTP.

## PIN authorization

| Method | Path | Use |
| --- | --- | --- |
| `POST` | `/security/pin` | Set the account PIN. |
| `PUT` | `/security/pin` | Change the account PIN using PIN-token authorization. |
| `POST` | `/security/pin/challenge` | Request a purpose-bound challenge. |
| `POST` | `/security/pin/verify` | Verify `{challenge_id, pin, purpose}` and receive a short-lived, single-use PIN token. |

Never send the PIN in a purchase request. Send the verification token as `X-Pin-Token` on the transaction request.

## Home, product catalog, and inquiry

| Method | Path | Use |
| --- | --- | --- |
| `GET` | `/home` | Home dashboard, balance summary, categories, and recent transactions. |
| `GET` | `/products/categories` | Available product categories. |
| `GET` | `/products?category={category}&provider={provider}&product_type={type}` | Product catalog. All query values are optional. |
| `GET` | `/products/operator-prefix?phone={phone}&category={category}` | Resolve operator/products from a phone prefix. |
| `POST` | `/inquiry` | Create bill inquiry with `{sku_code, customer_number}`. |

An inquiry response supplies the customer/bill details, amount, fee, inquiry ID, and expiry needed by checkout. Checkout must use the selected SKU and valid inquiry ID; the server recalculates and validates the amount.

For open-denomination products, `amount` is sent in minor units (cents) together with the selected SKU and original `inquiry_id`. Use the fee from that still-valid inquiry; the Laravel API validates the amount and quote.

## Transactions

| Method | Path | Use |
| --- | --- | --- |
| `POST` | `/transactions` | Create a purchase with `{sku_code, customer_number, inquiry_id?, amount?}`. Requires `Idempotency-Key` and `X-Pin-Token`. |
| `GET` | `/transactions?page={page}&status={status}` | Transaction history. |
| `GET` | `/transactions/{id}` | Transaction status/details. |
| `GET` | `/transactions/recovery` | Recover a submitted purchase after restart using the original `Idempotency-Key`. This lookup does not submit a purchase. |

The create response is normally `201` with a transaction that may still be `PENDING`/`PROCESSING`. The client must show an unconfirmed state until Laravel reports a terminal status. For a duplicate key, Laravel may return `409 IDEMPOTENCY_CONFLICT` with the original response; a mismatched payload is an error and must not be silently retried as a new purchase. For PLN prepaid receipts, show `serial_number` as the token; `ref_id` is an audit reference.

## Wallet and top-up

| Method | Path | Use |
| --- | --- | --- |
| `GET` | `/wallet` | Current wallet balance. |
| `GET` | `/wallet/channels` | Available top-up channels. |
| `GET` | `/wallet/mutations?page={page}&type={type}` | Wallet ledger/mutations. |
| `POST` | `/wallet/topup` | Create top-up with `{amount, method, payment_gateway}` and `Idempotency-Key`. |
| `GET` | `/wallet/topup/{id}` | Read the authenticated user's latest top-up status. |

After returning from the payment gateway, the app confirms top-up status with Laravel before showing the wallet as credited. On timeout or app restart, resume the saved intent with the original idempotency key; do not create a second top-up with a new key while the first is unresolved.

## Favorites

Laravel exposes authenticated per-user CRUD at `/favorites`. Profile → Nomor Favorit and the e-wallet transaction screen load 20 items at a time and request the next page near the end of the list. The e-wallet screen sends `service=emoney`. In Profile, search and category filters load remaining pages as needed. Both lists use `meta.last_page` and `meta.total`. Flutter creates favorites with `POST /favorites`, edits them with `PATCH /favorites/{id}`, and removes them with `DELETE /favorites/{id}`. A favorite includes a destination number or ID, an optional label, and a provider code when applicable. Laravel reports duplicate destinations for the same service and provider with `FAVORITE_ALREADY_EXISTS` (409).

## Notifications & Inbox Sync

Laravel exposes authenticated notifications and broadcast messages at `/notifications`, `/notifications/{id}/read`, and `/notifications/read-all`. `NotificationFeedNotifier` (`lib/features/notifications/presentation/notification_notifier.dart`) loads up to 50 cached items per `accountId` from `NotificationLocalStore` (`SecureStorageService`) immediately, then fetches only newer entries via `GET /notifications?after_id={latestId}` and persists read-state updates locally.
