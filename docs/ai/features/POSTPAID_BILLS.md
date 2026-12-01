# Feature: Postpaid Bills (PDAM, BPJS, Internet) — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `BillTransactionScreen` (`lib/features/products/presentation/bill_transaction_screen.dart`)
- **Supported Billers**:
  - PDAM (Regional municipal water utilities across Indonesia)
  - BPJS Kesehatan (National healthcare insurance)
  - Internet & Cable TV (IndiHome, First Media, MyRepublic, Biznet)

## 2. Inquiry-First Workflow
Postpaid bills cannot be purchased blindly; they strictly follow an **Inquiry -> Bill Presentation -> Payment** cycle.
1. Customer selects regional provider and enters customer number / BPJS family number.
2. App requests the selected SKU and customer number from Laravel and reads the bill amount and admin fee.
3. If no bill is due, an informative empty state indicates the account is up to date.
4. If a bill is due, user reviews the billing period, breakdown, and confirms payment.


## PDAM and BPJS live checkout
Load active postpaid products from the selected service category. The catalog SKU
selected by the customer is used for both inquiry and payment. Changing the
product, customer number, or mode invalidates the inquiry. Check expiry before
and after PIN entry.

The payment payload uses the inquiry ID and original amount in minor units.
The screen shows the total including the admin fee. The Laravel PPOB simulator
includes PDAM and BPJS fixtures. Use `SBX-BPJS-TAGIHAN` with
`9900000000000001` (success), `9900000000000002` (rejected), or
`9900000000000003` (pending before the status check succeeds).
