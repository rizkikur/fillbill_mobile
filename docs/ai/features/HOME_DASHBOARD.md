# Feature: Home & Dashboard — FillBill Mobile

## 1. Overview & UI Components
The primary landing hub of FillBill Mobile upon successful authentication.

- **Screen**: `HomeScreen` (`lib/features/home/presentation/screens/home_screen.dart`)
- **Sub-Widgets**:
  - `BalanceCard` (`lib/features/home/presentation/widgets/balance_card.dart`): Displays current wallet balance with visibility toggle (eye icon), quick top-up shortcut, and transfer action.
  - `ServiceGrid` (`lib/features/home/presentation/widgets/service_grid.dart`): 8-item grid for quick navigation to PPOB categories (Pulsa, PLN, E-Money, Game, BPJS, PDAM, etc.).
  - `PromoBannerSlider` (`lib/features/home/presentation/widgets/promo_banner_slider.dart`): Carousel of active marketing discounts and campaigns.
  - `RecentTransactionsCard` (`lib/features/home/presentation/widgets/recent_transactions_card.dart`): Summary of the 3 most recent user transactions with a link to full history.

## 2. State & Dependencies
- `homeNotifierProvider` loads the dashboard when created. Pull-to-refresh and changes to the wallet or transactions can request fresh data.
- Reads `walletNotifierProvider` to render balance.
- Reads `userProvider` to display personalized greeting.
- Embedded in `MainNavShell` (tab 0).

## UI behavior
- The service shortcuts use a four-column grid for quick scanning across the main PPOB categories.
- Live mode does not display a demo balance while dashboard data is unavailable; demo mode reads the local wallet fixture.
- Pending bill payments and pending top-ups appear as separate recovery cards above the balance.
- Inbox samples are shown in Debug demo mode. In live mode, `NotificationsScreen` uses `notificationFeedProvider` (`NotificationLocalStore` + incremental `GET /api/v1/notifications?after_id=...` sync), showing cached notifications/messages immediately with pull-to-refresh and read-state sync, or `EmptyDataView` when no live items exist.
