# Feature: E-Wallet Top-Up — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `EmoneyTransactionScreen` (`lib/features/products/presentation/emoney_transaction_screen.dart`), opened from **E-Wallet** on Home.
- **Supported E-Wallets**: GoPay, OVO, DANA, ShopeePay, LinkAja, Maxim.

## 2. Workflow
1. On Step 0, user selects a target e-wallet provider or taps a saved favorite / recent top-up destination. Opening Step 0 does not fetch the e-wallet catalog upfront; products load only after a wallet or favorite is selected and are cached in memory for the screen session. Returning to Step 0 or tapping another wallet card clears the phone input.
2. On Step 1, user enters a 10–14 digit destination phone number (auto-formatted with `IndonesianPhoneDashInputFormatter` as `0812-3456-7890`, normalizing `+62`/`62`/`0062` prefixes) or picks a number from the system contact picker.
3. Tapping **Lanjutkan** on Step 1 (or selecting a Favorite/History item on Step 0) runs `inquireProduct` against Laravel before entering Step 2.
4. Step 2 displays the verified customer name in bold (with a `Terverifikasi` badge) above `<Wallet> • <formatted number>`, followed by a Stitch-style single-container nominal input with live inline min/max validation and preset nominal chips. Final confirmation reuses the fresh inquiry without duplicating the request.

## Favorite destinations

In live mode, users can manage e-wallet destinations from **Profil → Nomor Favorit** by selecting **Top Up E-Wallet**. On the E-Wallet Step 0 hub (`EwalletFavoritesSection`), the screen follows the 3-rule display without **Atur** or **Tambah Favorit** buttons:
- No favorites and no e-wallet history: the section stays hidden.
- Has history but no favorites: shows up to 2 recent e-wallet destinations with an outline star button to save via popup.
- Has saved favorites: shows up to 1 recent history item + saved favorites with filled gold star buttons to remove.
Selecting any favorite or history item jumps straight to Step 2 after running `inquireProduct`. Debug Mockup displays local sample destinations.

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
