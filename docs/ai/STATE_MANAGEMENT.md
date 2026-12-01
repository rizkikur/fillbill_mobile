# State Management — FillBill Mobile

This document details the state management implementation using `flutter_riverpod` (v2.6.1).

## 1. State Management Architecture
The codebase strictly adopts Riverpod providers and StateNotifiers. No global mutable variables or alternative frameworks (GetX, BLoC) are permitted.

```mermaid
graph TD
    UI[ConsumerWidget / ConsumerStatefulWidget] -->|ref.watch| Provider[Riverpod Provider / StateNotifierProvider]
    UI -->|ref.read.action| Notifier[StateNotifier Implementation]
    Notifier -->|Mutates| State[Immutable State Class]
    Notifier -->|Calls| Repository[Domain Repository Interface]
    Repository -->|Emits Data| Notifier
    State -->|Triggers Rebuild| UI
```

## 2. Core Providers Inventory

### 2.1 Core & Network Providers
| Provider | Type | Responsibility |
| :--- | :--- | :--- |
| `dioClientProvider` | `Provider<DioClient>` | Singleton Dio client with interceptors |
| `secureStorageServiceProvider` | `Provider<SecureStorageService>` | Encrypted secure storage service |
| `biometricServiceProvider` | `Provider<BiometricService>` | Local authentication / biometrics wrapper |
| `mockupModeProvider` | `StateNotifierProvider<MockupModeNotifier, bool>` | Persisted app-wide Live API / Mockup mode; its single UI switch is in Profile settings |

### 2.2 Feature Notifiers & Providers
| Provider | State Type | Controller / Notifier | Responsibility |
| :--- | :--- | :--- | :--- |
| `authNotifierProvider` | `AuthState` | `AuthNotifier` | Tracks authentication lifecycle, token, login/logout |
| `walletNotifierProvider` | `AsyncValue<WalletEntity>` | `WalletNotifier` | Fetches wallet balance and manages top-up submissions |
| `productNotifierProvider` | `AsyncValue<List<ProductEntity>>` | `ProductNotifier` | Loads catalog for selected category & filters |
| `inquiryNotifierProvider` | `AsyncValue<InquiryEntity?>` | `InquiryNotifier` | Handles customer meter inquiry before payment |
| `transactionNotifierProvider` | `AsyncValue<TransactionEntity?>` | `TransactionNotifier` | Executes idempotent checkout & tracks payment status |
| `transactionHistoryProvider` | `AsyncValue<List<TransactionEntity>>` | `TransactionHistoryNotifier` | Fetches historical transactions with pagination |

## 3. State Lifecycle & Error Handling Pattern
Notifiers encapsulate loading, data, and error states using Either sealed classes or `AsyncValue`:

```dart
class InquiryNotifier extends StateNotifier<AsyncValue<InquiryEntity?>> {
  final ProductRepository _repository;
  InquiryNotifier(this._repository) : super(const AsyncValue.data(null));

  Future<void> performInquiry(String customerId, String sku) async {
    state = const AsyncValue.loading();
    try {
      final result = await _repository.inquireCustomer(customerId, sku);
      state = AsyncValue.data(result);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void reset() => state = const AsyncValue.data(null);
}
```

## 4. UI Consumption Best Practices
- Use `ref.watch(provider)` inside `build()` to rebuild widgets reactively.
- Use `ref.read(provider.notifier).method()` inside button callbacks or event handlers to avoid unwanted rebuilds.
- Handle state variations using `.when()`:
```dart
ref.watch(walletNotifierProvider).when(
  data: (wallet) => Text(CurrencyFormatter.format(wallet.balance)),
  loading: () => const AppProgressIndicator(),
  error: (err, stack) => Text('Error: $err'),
);
```
