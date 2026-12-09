import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../domain/transaction_entity.dart';

class PendingPayment {
  final String key;
  final TransactionEntity preview;
  final int? inquiryId;
  final int? amount;

  const PendingPayment({
    required this.key,
    required this.preview,
    this.inquiryId,
    this.amount,
  });

  factory PendingPayment.decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    return PendingPayment(
      key: json['key'] as String,
      preview: TransactionEntity.fromJson(
        json['preview'] as Map<String, dynamic>,
      ),
      inquiryId: json['inquiry_id'] as int?,
      amount: json['amount'] as int?,
    );
  }

  String encode() => jsonEncode({
    'key': key,
    'inquiry_id': inquiryId,
    'amount': amount,
    'preview': {
      'sku_code': preview.skuCode,
      'product_name': preview.productName,
      'category_code': preview.productCategoryCode,
      'customer_number': preview.customerNumber,
      'amount': preview.amountCents,
      'amount_display': preview.amountDisplay,
      'sell_price': preview.sellPriceCents,
      'sell_price_display': preview.sellPriceDisplay,
      if (preview.promoCode != null) 'promo_code': preview.promoCode,
      if (preview.discountCents > 0) 'discount': preview.discountCents,
      if (preview.discountDisplay.isNotEmpty) 'discount_display': preview.discountDisplay,
      if (preview.cashbackCents > 0) 'cashback': preview.cashbackCents,
      if (preview.cashbackDisplay.isNotEmpty) 'cashback_display': preview.cashbackDisplay,
      'status': 'unconfirmed',
      'created_at': preview.createdAt?.toIso8601String(),
    },
  });
}

class PaymentRecoveryStore {
  final SecureStorageService _storage;
  Future<void> _writes = Future<void>.value();

  PaymentRecoveryStore(this._storage);

  Future<PendingPayment?> read(String scope) async {
    final value = await _storage.readPendingPayment(scope);
    return value == null ? null : PendingPayment.decode(value);
  }

  Future<PendingPayment> reserve(String scope, PendingPayment payment) =>
      _serialize(() async {
        final existing = await read(scope);
        if (existing != null) return existing;
        await _storage.savePendingPayment(scope, payment.encode());
        return payment;
      });

  Future<void> clear(String scope, String key) => _serialize(() async {
    if ((await read(scope))?.key == key) {
      await _storage.clearPendingPayment(scope);
    }
  });

  Future<T> _serialize<T>(Future<T> Function() action) {
    final next = _writes.then((_) => action());
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }
}

final paymentRecoveryStoreProvider = Provider<PaymentRecoveryStore>((ref) {
  return PaymentRecoveryStore(ref.watch(secureStorageProvider));
});

final paymentRecoveryScopeProvider = Provider<String?>((ref) {
  if (ref.watch(mockupModeProvider)) return null;
  final userId = ref.watch(
    authNotifierProvider.select(
      (state) =>
          state.status == AuthStatus.authenticated ? state.user?.id : null,
    ),
  );
  if (userId == null || userId <= 0) return null;
  return base64Url.encode(
    utf8.encode('${AppConfig.instance.apiBaseUrl}|$userId'),
  );
});

final pendingPaymentProvider = FutureProvider<PendingPayment?>((ref) {
  final scope = ref.watch(paymentRecoveryScopeProvider);
  if (scope == null) return Future.value();
  return ref.watch(paymentRecoveryStoreProvider).read(scope);
});

Future<TransactionEntity?> findSubmittedPayment(
  DioClient client,
  String key,
) async {
  try {
    final response = await client.get<Map<String, dynamic>>(
      '/transactions/recovery',
      options: Options(headers: {'Idempotency-Key': key}),
    );
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const AppException(
        message: 'Status pembayaran belum dapat dibaca.',
      );
    }
    final result = TransactionEntity.fromJson(data);
    if (result.id <= 0) {
      throw const AppException(
        message: 'Status pembayaran belum dapat dibaca.',
      );
    }
    return result;
  } on AppException catch (error) {
    if (error.code == 'PAYMENT_RECOVERY_NOT_FOUND') return null;
    rethrow;
  }
}
