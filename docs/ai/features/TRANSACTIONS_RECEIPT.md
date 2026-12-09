# Feature: Transactions & Receipt — FillBill Mobile

## 1. Overview & UI Screens
- **History**: `TransactionHistoryScreen` (`lib/features/transactions/presentation/screens/transaction_history_screen.dart`)
- **Detail**: `TransactionDetailScreen` (`lib/features/transactions/presentation/screens/transaction_detail_screen.dart`)
- **Receipt**: `ReceiptScreen` (`lib/features/transactions/presentation/screens/receipt_screen.dart`)
- **Notifier**: `TransactionNotifier` (`transactionNotifierProvider`) & `TransactionHistoryNotifier`

## 2. Receipt Display & Sharing
- Receipts show transaction status badge (Success, Pending, Failed), payment method, product details, and fee breakdown.
- Receipts and history display the fulfillment serial only for successful orders. Supplier references are separate from serials. Failed orders show the backend reason when available, the FillBill reference, and where to check wallet mutations.
- **Electricity Token Box**: Prominently highlights the 20-digit token PIN (`serial_number`). A copy-to-clipboard button allows 1-tap copying.
- **1-Tap Save Favorite**: When a live transaction succeeds and the destination is not already saved, `ReceiptScreen` shows a `Simpan ke Favorit` action that saves the destination directly via `FavoriteRepository`.
- **Export / Share**: Rendered as a clean receipt card suitable for screenshot or sharing with customers.
