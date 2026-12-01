# Testing Guide — FillBill Mobile

This guide covers testing practices, test execution, and existing test suites for `fillbill_mobile`.

## 1. Test Architecture
The test suite is located in `fillbill_mobile/test/` and currently contains 28 `*_test.dart` files:
- **Unit Tests**: Domain entities, utilities, formatters, and network interceptors.
- **Notifier / State Tests**: Verification of Riverpod `StateNotifier` transitions (e.g. `AuthNotifier`, `InquiryNotifier`).
- **Widget Tests**: Individual UI components, input validation, and screen rendering.

## 2. Executing Tests
Run all unit and widget tests:
```bash
flutter test
```

Run tests with coverage output:
```bash
flutter test --coverage
```

Run a specific test suite:
```bash
flutter test test/features/products/inquiry_notifier_test.dart
```

## 3. Mocking Strategy
- Mocking Repositories and HTTP clients is handled with custom mocks or Riverpod overrides:
```dart
final container = ProviderContainer(
  overrides: [
    productRepositoryProvider.overrideWithValue(MockProductRepository()),
  ],
);
```
- In addition, `MockInterceptor` provides fixture responses for full network pipeline integration tests without live servers.
