import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../auth/presentation/auth_notifier.dart';

class PendingTopupIntent {
  final String idempotencyKey;
  final int amountCents;
  final String method;
  final String paymentGateway;
  final String channelCode;
  final String channelName;
  final int? topupId;

  const PendingTopupIntent({
    required this.idempotencyKey,
    required this.amountCents,
    required this.method,
    required this.paymentGateway,
    required this.channelCode,
    required this.channelName,
    this.topupId,
  });

  factory PendingTopupIntent.decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    return PendingTopupIntent(
      idempotencyKey: json['idempotency_key'] as String,
      amountCents: json['amount_cents'] as int,
      method: json['method'] as String,
      paymentGateway: json['payment_gateway'] as String,
      channelCode: json['channel_code'] as String,
      channelName: json['channel_name'] as String,
      topupId: json['topup_id'] as int?,
    );
  }

  String encode() => jsonEncode({
        'idempotency_key': idempotencyKey,
        'amount_cents': amountCents,
        'method': method,
        'payment_gateway': paymentGateway,
        'channel_code': channelCode,
        'channel_name': channelName,
        'topup_id': topupId,
      });

  PendingTopupIntent withTopupId(int id) => PendingTopupIntent(
        idempotencyKey: idempotencyKey,
        amountCents: amountCents,
        method: method,
        paymentGateway: paymentGateway,
        channelCode: channelCode,
        channelName: channelName,
        topupId: id,
      );

  bool matches({
    required int amount,
    required String method,
    required String gateway,
    required String channelCode,
  }) =>
      amountCents == amount &&
      this.method == method &&
      paymentGateway == gateway &&
      this.channelCode == channelCode;
}

class TopupRecoveryStore {
  final SecureStorageService _storage;

  TopupRecoveryStore(this._storage);

  Future<PendingTopupIntent?> read(String scope) async {
    final value = await _storage.readPendingPayment(scope);
    return value == null ? null : PendingTopupIntent.decode(value);
  }

  Future<void> save(String scope, PendingTopupIntent intent) =>
      _storage.savePendingPayment(scope, intent.encode());

  Future<void> clear(String scope, String key) async {
    if ((await read(scope))?.idempotencyKey == key) {
      await _storage.clearPendingPayment(scope);
    }
  }
}

final topupRecoveryScopeProvider = Provider<String?>((ref) {
  if (ref.watch(mockupModeProvider)) return null;
  final userId = ref.watch(
    authNotifierProvider.select(
      (state) =>
          state.status == AuthStatus.authenticated ? state.user?.id : null,
    ),
  );
  if (userId == null || userId <= 0) return null;
  final scope = base64Url.encode(
    utf8.encode('${AppConfig.instance.apiBaseUrl}|$userId'),
  );
  return 'topup_v1_$scope';
});

final topupRecoveryStoreProvider = Provider<TopupRecoveryStore>((ref) {
  return TopupRecoveryStore(ref.watch(secureStorageProvider));
});

final pendingTopupProvider = FutureProvider<PendingTopupIntent?>((ref) {
  final scope = ref.watch(topupRecoveryScopeProvider);
  if (scope == null) return Future.value();
  return ref.watch(topupRecoveryStoreProvider).read(scope);
});
