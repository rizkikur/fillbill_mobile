# Feature: Wallet & Top-Up — FillBill Mobile

## 1. Overview & Responsibilities
Provides complete wallet ledger visibility, balance replenishment, and peer-to-peer transfers.

- **Screens & Sheets**:
  - `WalletScreen` (`lib/features/wallet/presentation/screens/wallet_screen.dart`)
  - `TopUpScreen` (`lib/features/wallet/presentation/screens/topup_screen.dart`)
  - `TransferScreen` (`lib/features/wallet/presentation/screens/transfer_screen.dart`)
  - `QuickTopUpSheet` (`lib/core/widgets/quick_topup_sheet.dart`)
- **State Notifier**: `WalletNotifier` (`walletNotifierProvider`)
- **Repository**: `WalletRepository` (`lib/features/wallet/data/repositories/wallet_repository.dart`)

## 2. Business Rules & Channels
- **Top-Up Channels**: Bank Virtual Account (BCA, Mandiri, BRI, BNI), QRIS Instant, and Retail Outlets.
- **Minimum Top-Up**: Rp 10,000.
- **Transfer Requirements**: Requires destination user phone/account check and 6-digit PIN confirmation.


## Live confirmation
Both top-up entry points use the same live flow. Flutter reuses the creation
key for the same amount, method, and gateway while the attempt is unresolved.
After the top-up ID is known, Flutter checks its status without creating a new
payment. Returning from the gateway opens a bounded status check against Laravel.
Only a `paid` response triggers the success message and wallet refresh.

Pending live attempts are stored in account and API scoped secure storage. On
returning to the app, the home and top-up screens show a recovery card. If the
Laravel top-up ID is known, recovery checks its owner-scoped status endpoint; if
the original response was lost, it replays the creation request with the same
idempotency key so Laravel returns the original top-up instead of creating a
second payment. Terminal results clear the saved intent. A different top-up is
blocked until the unresolved attempt is checked. Demo mode does not read or
write live recovery state.

The top-up form keeps the nominal, channel, fee, and total visible as separate
steps. Selected channel outlines use a darker brand green for clearer contrast,
and the payment method selection exposes its selected state to accessibility
services. Live balance placeholders do not show the demo wallet amount.

The Top Up button inside the wallet balance card uses a content-sized width so
it fits next to the account limit under the app's button theme.
