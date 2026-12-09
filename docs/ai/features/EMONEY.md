# Feature: E-Wallet Top-Up — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `EmoneyTransactionScreen` (`lib/features/products/presentation/emoney_transaction_screen.dart`), opened from **E-Wallet** on Home.
- **Supported E-Wallets**: GoPay, OVO, DANA, ShopeePay, LinkAja, Maxim.

## 2. Workflow
1. User selects target e-wallet provider.
2. User enters a destination phone number or selects a number from the system contact picker on Android or iOS. The picker returns the selected number only, and Indonesian mobile numbers are filled in as `08…`.
3. Denominations for the provider are listed with admin fees clearly calculated.
4. User selects nominal and validates target recipient before confirming payment.

## Favorite destinations

In live mode, users can manage e-wallet destinations from **Profil → Nomor Favorit** by selecting **Top Up E-Wallet**. The top-up screen also offers **Daftar Favorit** and **Atur**. It loads up to 20 favorites per page as the user scrolls and shares the loading and empty-state cards with Profile. Selecting a favorite fills its e-wallet and destination number before the usual confirmation. Each active account has its own list. Debug Mockup displays local sample destinations on the top-up screen.

## Laravel sandbox
Use `SBX-DANA-OPEN` with `081900000001` (success), `081900000002`
(rejected), or `081900000003` (pending before a status check succeeds).
The backend fixture uses an admin fee of Rp1.500 and accepts the user-selected
nominal as `amount` in minor units. The simulator catalog is available by
`category=emoney` without the `provider=dana` filter.


## Live checkout
The catalog publishes operator and provider codes, fixed denomination, and
open-amount bounds. Flutter selects by wallet operator or provider and uses an
active SKU from that catalog. It checks the destination using that SKU before
showing payment confirmation. Changing the destination, amount, wallet, or mode
invalidates the confirmation.

For open amounts, Laravel requires a valid inquiry owned by the user for the
same product and destination. The amount must be whole rupiah within the catalog
bounds. The debit uses the fee recorded in the inquiry and reusing the same
payment idempotency key recovers the original transaction.

Release builds using the default Flutter entry point select the production API.
For local HTTP testing, use the development entry point and isolated Laravel
sandbox database.
