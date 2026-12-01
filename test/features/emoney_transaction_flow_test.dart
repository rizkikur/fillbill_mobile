import 'dart:async';

import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/features/products/data/product_remote_data_source.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/products/presentation/emoney_transaction_screen.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _UnusedRemote implements ProductRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Catalog extends ProductRepository {
  _Catalog() : super(_UnusedRemote());

  final requests = <(String, String)>[];
  final responses = <Completer<Map<String, dynamic>>>[];

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    expect(category, 'emoney');
    expect(provider, isNull);
    return [
      ProductEntity.fromJson({
        'sku_code': 'SBX-DANA-OPEN',
        'name': 'DANA Sandbox',
        'operator_code': 'DANA',
        'provider_code': 'fillbill_sandbox',
        'open_amount': true,
        'min_amount': 1000000,
        'max_amount': 1000000000,
        'admin_fee': 150000,
      }),
    ];
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) {
    requests.add((skuCode, customerNumber));
    final response = Completer<Map<String, dynamic>>();
    responses.add(response);
    return response.future;
  }
}

Map<String, dynamic> _inquiry(String number) => {
  'id': 41,
  'status': 'success',
  'customer_number': number,
  'customer_name': 'Pelanggan Terverifikasi',
  'admin_fee': 150000,
  'product': {'sku_code': 'SBX-DANA-OPEN'},
  'expires_at': DateTime.now()
      .add(const Duration(minutes: 5))
      .toIso8601String(),
};

void main() {
  testWidgets(
    'live DANA uses catalog bounds, current inquiry, and exact checkout payload',
    (tester) async {
      AppConfig.initialize(AppConfig.dev());
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Catalog();
      ReceiptArgs? payment;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const EmoneyTransactionScreen(),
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
          overrides: [productRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoney_wallet_dana')));
      await tester.pumpAndSettle();

      final next = find.widgetWithText(ElevatedButton, 'Lanjutkan');
      Future<void> enter(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
      }

      await enter('081900000001');
      await tester.tap(next);
      await tester.pumpAndSettle();
      await enter('9999');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      await enter('10000001');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      for (final amount in ['10000', '10000000']) {
        await enter(amount);
        expect(tester.widget<ElevatedButton>(next).onPressed, isNotNull);
      }
      await enter('23456');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pump();
      expect(repo.requests.single, ('SBX-DANA-OPEN', '081900000001'));

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await enter('081900000003');
      repo.responses.first.complete(_inquiry('081900000001'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Top-up'), findsNothing);

      await tester.tap(next);
      await tester.pumpAndSettle();
      await enter('23456');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pump();
      expect(repo.requests.last, ('SBX-DANA-OPEN', '081900000003'));
      repo.responses.last.complete(_inquiry('081900000003'));
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Top-up'), findsOneWidget);
      expect(find.text('Pelanggan Terverifikasi'), findsWidgets);
      expect(find.text('Rp. 24.956'), findsOneWidget);
      tester
          .widget<SlideToPayButton>(find.byType(SlideToPayButton))
          .onCompleted();
      await tester.pumpAndSettle();
      for (final digit in '123456'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(payment?.transaction.skuCode, 'SBX-DANA-OPEN');
      expect(payment?.transaction.customerNumber, '081900000003');
      expect(payment?.transaction.sellPriceCents, 2495600);
      expect(payment?.inquiryId, 41);
      expect(payment?.amount, 2345600);
    },
  );
}
