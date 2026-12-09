# Feature: PLN Transactions (Token & Postpaid) — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `PlnTransactionScreen` (`lib/features/products/presentation/pln_transaction_screen.dart`)
- **Tab 1**: PLN Token (Prepaid electricity token)
- **Tab 2**: PLN Tagihan (Postpaid monthly electricity bill)

## 2. Critical Rules & Validation Sequence
1. **Input Validation**: The customer or meter ID must strictly match `^[0-9]{11,12}$` (11 to 12 numeric digits).
2. **Product Display Gate**: Product denominations (20k, 50k, 100k, 200k, 500k, 1M) are hidden or disabled until the customer ID passes validation.
3. **Inquiry in confirmation**: Selecting a token opens confirmation immediately with the meter number and product price. Customer details load in the same sheet. Payment is disabled until verification succeeds. On failure, the error and retry action appear in the sheet. Closing the sheet discards the pending response.
4. **Token PIN Display**: On completed purchase, the resulting 20-digit token code must be extracted from the `serial_number` field (e.g. `3797-4760-0161-1083-4669`) and NOT `ref_id`.


## Live payment
- The app-wide Mockup toggle lives in Profile settings and applies to both PLN tabs.
- The live token catalog comes from Laravel. An empty response offers reload. Demo denominations are available in demo mode.
- Checkout keeps the inquiry number and ID through PIN entry and rechecks expiry before submitting.
- On live postpaid PLN, select the active `PLNPOST` product when available or the sole active postpaid electricity product. Keep its SKU through inquiry and checkout.
- On postpaid PLN, `POST /transactions` sends the original inquiry `amount` and `inquiry_id`. The confirmation displays `total_amount`, which includes `admin_fee`.
- A successful PLN token receipt only labels a valid 20-digit `serial_number` as the electricity token. The supplier reference has a separate label.
