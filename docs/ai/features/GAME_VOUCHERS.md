# Feature: Game Vouchers — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `GameVoucherScreen` (`lib/features/products/presentation/screens/game_voucher_screen.dart`)
- **Supported Games**: Mobile Legends: Bang Bang, Free Fire, PUBG Mobile, Genshin Impact, Valorant.

## 2. Input Fields & Verification
- Requires Game User ID and Zone ID / Server ID (for games like Mobile Legends).
- Inquires player in-game username to prevent misdirected diamond purchases.
- Returns diamond denomination packages with direct wallet deduction.
