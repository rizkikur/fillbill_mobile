# Data Models & Entities — FillBill Mobile

This document details the domain entities, Data Transfer Objects (DTOs), serialization strategies, and local storage mappings.

## 1. Domain Entities (`lib/features/*/domain/entities/`)

### 1.1 `UserEntity` (`lib/features/auth/domain/entities/user_entity.dart`)
Represents the authenticated user's core identity:
```dart
class UserEntity {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String? avatarUrl;
  final bool hasPin;
  final bool isVerified;
  // Constructor & copyWith
}
```

### 1.2 `ProductEntity` (`lib/features/products/domain/entities/product_entity.dart`)
Represents a billable SKU in the catalog:
```dart
enum ProductType { pulsa, data, plnToken, plnPostpaid, emoney, game, pdam, bpjs }

class ProductEntity {
  final String sku;
  final String name;
  final String description;
  final ProductType category;
  final String brand;
  final double price;
  final double adminFee;
  final bool isActive;
  // Getters: double get totalPrice => price + adminFee;
}
```

### 1.3 `InquiryEntity` (`lib/features/products/domain/entities/inquiry_entity.dart`)
Represents the validation and billing inquiry returned before payment:
```dart
class InquiryEntity {
  final String customerId;
  final String customerName;
  final String tariffPower; // e.g. "R1/900VA"
  final String billPeriod;  // e.g. "Nov 2026"
  final double amount;
  final double adminFee;
  final double totalPayment;
  final Map<String, dynamic>? additionalData;
}
```

### 1.4 `TransactionEntity` (`lib/features/transactions/domain/entities/transaction_entity.dart`)
Represents a financial transaction record:
```dart
enum TransactionStatus { pending, success, failed, processing }

class TransactionEntity {
  final String transactionId;
  final String refId;
  final String sku;
  final String productName;
  final String customerId;
  final String customerName;
  final double amount;
  final double adminFee;
  final double totalAmount;
  final TransactionStatus status;
  final String? serialNumber; // 20-digit electricity token or SN voucher
  final DateTime createdAt;
  final String paymentMethod;
}
```

### 1.5 `WalletEntity` (`lib/features/wallet/domain/entities/wallet_entity.dart`)
Represents current user balance and limits:
```dart
class WalletEntity {
  final double balance;
  final String currency;
  final String status;
  final double dailyLimit;
  final double remainingLimit;
}
```

---

## 2. Serialization & DTOs (`lib/features/*/data/models/`)
All network interactions utilize explicit `.fromJson()` and `.toJson()` mapping methods with defensive null checks to prevent runtime parsing crashes.

Example: `UserDto.fromJson(Map<String, dynamic> json)`:
```dart
factory UserDto.fromJson(Map<String, dynamic> json) {
  return UserDto(
    id: json['id'] as int? ?? 0,
    name: json['name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    avatarUrl: json['avatar_url'] as String?,
    hasPin: json['has_pin'] as bool? ?? false,
    isVerified: json['is_verified'] as bool? ?? false,
  );
}
```

---

## 3. Local Storage Mappings
Managed via `SecureStorageService` and `StorageKeys`:

| Key Name | Constant | Storage Type | Security Level | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `auth_token` | `StorageKeys.authToken` | Secure Storage (Keystore/Keychain) | High (Encrypted) | Bearer JWT / Sanctum auth token |
| `user_profile`| `StorageKeys.userProfile` | Secure Storage | High (Encrypted) | Cached User JSON profile |
| `biometric_opt_in` | `StorageKeys.biometricEnabled` | Secure Storage | Medium | True if user toggled TouchID/FaceID |
| `saved_pin_hash` | `StorageKeys.pinHash` | Secure Storage | High (Encrypted) | Local PIN hash for offline auth |
| `mock_mode_flag` | `StorageKeys.mockupMode` | SharedPreferences | Low | Development mockup mode switch |
