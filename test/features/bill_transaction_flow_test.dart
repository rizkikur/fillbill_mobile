import 'dart:async';

import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/features/products/data/product_remote_data_source.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/products/presentation/bill_transaction_screen.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _UnusedSource implements ProductRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Catalog extends ProductRepository {
  _Catalog() : super(_UnusedSource());

  final requests = <(String, String)>[];
  final replies = <Completer<Map<String, dynamic>>>[];

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    expect(type, 'postpaid');
    final entries = category == 'pdam'
        ? {'PDAM-A': 'PDAM Utara', 'PDAM-B': 'PDAM Selatan'}
        : {'BPJS-UJI': 'BPJS Uji'};
    return entries.entries
        .map(
          (e) => ProductEntity.fromJson({'sku_code': e.key, 'name': e.value}),
        )
        .toList();
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) {
    requests.add((skuCode, customerNumber));
    final reply = Completer<Map<String, dynamic>>();
    replies.add(reply);
    return reply.future;
  }
}

Map<String, dynamic> _bill(String sku, String number) => {
  'id': 31,
  'product': {'sku_code': sku},
  'customer_number': number,
  'customer_name': 'Pelanggan Uji',
  'amount': 2000000,
  'admin_fee': 150000,
  'total_amount': 2150000,
  'status': 'success',
  'expires_at': DateTime.now()
      .add(const Duration(minutes: 5))
      .toIso8601String(),
};

void main() {
  setUp(() => AppConfig.initialize(AppConfig.dev()));

  testWidgets('PDAM uses the selected catalog SKU and drops a stale inquiry', (
    tester,
  ) async {
    final catalog = _Catalog();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [productRepositoryProvider.overrideWithValue(catalog)],
        child: const MaterialApp(home: BillTransactionScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<ProductEntity>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDAM Selatan').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '91000001');
    await tester.tap(find.text('Cek Rincian Tagihan'));
    await tester.pump();

    expect(catalog.requests, [('PDAM-B', '91000001')]);
    await tester.enterText(find.byType(TextField), '91000002');
    catalog.replies.single.complete(_bill('PDAM-B', '91000001'));
    await tester.pumpAndSettle();

    expect(find.text('Bayar Tagihan Sekarang'), findsNothing);
    expect(find.text('Pelanggan Uji'), findsNothing);
  });

  testWidgets(
    'BPJS forwards the inquiry amount and displays the fee-inclusive total',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final catalog = _Catalog();
      ReceiptArgs? payment;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const BillTransactionScreen(service: 'bpjs'),
          ),
          GoRoute(
            path: '/receipt',
            builder: (_, state) {
              payment = state.extra as ReceiptArgs;
              return const SizedBox.shrink();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [productRepositoryProvider.overrideWithValue(catalog)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '8888801234567890');
      await tester.tap(find.text('Cek Rincian Tagihan'));
      await tester.pump();
      expect(catalog.requests, [('BPJS-UJI', '8888801234567890')]);
      catalog.replies.single.complete(_bill('BPJS-UJI', '8888801234567890'));
      await tester.pumpAndSettle();
      expect(find.text('Rp. 21.500'), findsOneWidget);

      final pay = find.text('Bayar Tagihan Sekarang');
      await tester.ensureVisible(pay);
      await tester.tap(pay);
      await tester.pumpAndSettle();
      for (final digit in '123456'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(payment?.transaction.skuCode, 'BPJS-UJI');
      expect(payment?.transaction.customerNumber, '8888801234567890');
      expect(payment?.transaction.sellPriceCents, 2150000);
      expect(payment?.inquiryId, 31);
      expect(payment?.amount, 2000000);
    },
  );
}

