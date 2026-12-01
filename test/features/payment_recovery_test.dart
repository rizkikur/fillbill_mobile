import 'dart:async';

import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/transactions/data/payment_recovery_store.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/pending_payment_banner.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _payment = PendingPayment(
  key: 'test-payment-key',
  inquiryId: 7,
  amount: 2345600,
  preview: TransactionEntity(
    id: 0,
    skuCode: 'SBX-DANA-OPEN',
    productName: 'DANA Uji',
    customerNumber: '081900000001',
    amountCents: 2345600,
    amountDisplay: 'Rp. 23.456',
    sellPriceCents: 2495600,
    sellPriceDisplay: 'Rp. 24.956',
    status: 'pending',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    'a new store restores the exact request and isolates other accounts',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final first = PaymentRecoveryStore(SecureStorageService());
      const scope = 'backend-user-1';
      await first.reserve(scope, _payment);

      final restarted = PaymentRecoveryStore(SecureStorageService());
      final recovered = await restarted.read(scope);
      expect(recovered?.key, _payment.key);
      expect(recovered?.amount, _payment.amount);
      expect(recovered?.inquiryId, _payment.inquiryId);
      expect(
        recovered?.preview.customerNumber,
        _payment.preview.customerNumber,
      );
      expect(await restarted.read('backend-user-2'), isNull);
      expect(recovered?.encode(), isNot(contains('"pin"')));

      await restarted.clear(scope, 'another-key');
      expect(await restarted.read(scope), isNotNull);
      await restarted.clear(scope, _payment.key);
      expect(await restarted.read(scope), isNull);
    },
  );

  test(
    'Android reserve waits for native durable write acknowledgement',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel('fillbill/payment_recovery');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final writeStarted = Completer<void>();
      final acknowledge = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') return null;
        expect(call.method, 'write');
        expect(call.arguments['scope'], 'scope');
        writeStarted.complete();
        await acknowledge.future;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      var readyToSubmit = false;
      final reserved = PaymentRecoveryStore(
        SecureStorageService(),
      ).reserve('scope', _payment).then((_) => readyToSubmit = true);
      await writeStarted.future;
      expect(readyToSubmit, isFalse);
      acknowledge.complete();
      await reserved;
      expect(readyToSubmit, isTrue);
    },
  );

  test('concurrent attempts keep the first reserved key', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final store = PaymentRecoveryStore(SecureStorageService());
    final results = await Future.wait([
      store.reserve('scope', _payment),
      store.reserve(
        'scope',
        PendingPayment(key: 'second-key', preview: _payment.preview),
      ),
    ]);
    expect(results.map((r) => r.key), [_payment.key, _payment.key]);
  });

  testWidgets('reopened app links a saved payment to the recovery receipt', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await PaymentRecoveryStore(
        SecureStorageService(),
      ).reserve('scope', _payment);
      ReceiptArgs? args;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: PendingPaymentBanner()),
          ),
          GoRoute(
            path: '/receipt',
            builder: (_, state) {
              args = state.extra as ReceiptArgs;
              return const SizedBox.shrink();
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [paymentRecoveryScopeProvider.overrideWithValue('scope')],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pembayaran belum terkonfirmasi'));
      await tester.pumpAndSettle();

      expect(args?.pendingPayment?.key, _payment.key);
      expect(args?.transaction.status, 'unconfirmed');
      expect(args?.pinToExecute, isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
