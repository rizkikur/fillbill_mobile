# Feature: E-Money Top-Up — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `EmoneyScreen` (`lib/features/products/presentation/screens/emoney_screen.dart`)
- **Supported E-Wallets**: GoPay, OVO, DANA, ShopeePay, LinkAja, Maxim.

## 2. Workflow
1. User selects target e-wallet provider.
2. User enters destination phone number.
3. Denominations for the provider are listed with admin fees clearly calculated.
4. User selects nominal and validates target recipient before confirming payment.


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
