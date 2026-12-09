import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/network/dio_client.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/products/data/product_remote_data_source.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/products/presentation/emoney_transaction_screen.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
  testWidgets('E-Wallet favorites load the next page only near the end', (
    tester,
  ) async {
    AppConfig.initialize(
      AppConfig(
        environment: AppEnvironment.dev,
        apiBaseUrl: 'https://fillbill.test/api/v1',
        enableLogging: false,
      ),
    );
    final storage = _FavoriteTestStorage();
    final client = DioClient(storageService: storage);
    final firstPage = Completer<void>();
    final requestedPages = <int>[];

    client.rawDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) async {
          if (request.path == '/auth/me') {
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {'id': 42},
                },
              ),
            );
            return;
          }
          expect(request.path, '/favorites');
          expect(request.queryParameters['service'], 'emoney');
          expect(request.queryParameters['per_page'], 20);
          final page = request.queryParameters['page'] as int;
          requestedPages.add(page);
          if (page == 1) await firstPage.future;
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {
                'success': true,
                'meta': {'total': 21, 'last_page': 2},
                'data': [
                  for (
                    var item = page == 1 ? 1 : 21;
                    item <= (page == 1 ? 20 : 21);
                    item++
                  )
                    <String, dynamic>{
                      'id': item,
                      'service': 'emoney',
                      'provider_code': 'dana',
                      'label': 'Tujuan $item',
                      'customer_number':
                          '081900000${item.toString().padLeft(2, '0')}',
                    },
                ],
              },
            ),
          );
        },
      ),
    );
    final catalog = _Catalog();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioClientProvider.overrideWithValue(client),
          secureStorageProvider.overrideWithValue(storage),
          productRepositoryProvider.overrideWithValue(catalog),
        ],
        child: const MaterialApp(home: EmoneyTransactionScreen()),
      ),
    );
    await _pumpUntil(tester, () => requestedPages.isNotEmpty);
    expect(requestedPages, [1]);
    expect(find.bySemanticsLabel('Memuat daftar favorit'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    firstPage.complete();
    await _pumpUntil(tester, () => find.text('Tujuan 1').evaluate().isNotEmpty);
    expect(find.text('Tujuan 1'), findsOneWidget);
    expect(requestedPages, [1]);

    await tester.tap(find.text('Tujuan 1'));
    await tester.pump();
    await _pumpUntil(tester, () => catalog.responses.isNotEmpty);
    catalog.responses.last.complete(_inquiry('08190000001'));
    await tester.pumpAndSettle();
    expect(find.text('Nominal Top Up'), findsWidgets);
    expect(find.text('Pelanggan Terverifikasi'), findsOneWidget);
    expect(find.textContaining('0819-0000-001'), findsOneWidget);
  });

  testWidgets('E-Wallet phone form remains usable above the keyboard', (
    tester,
  ) async {
    AppConfig.initialize(AppConfig.dev());
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [productRepositoryProvider.overrideWithValue(_Catalog())],
        child: const MaterialApp(home: EmoneyTransactionScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'E-Wallet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('emoney_wallet_dana')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '081900000001');
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final next = find.widgetWithText(ElevatedButton, 'Lanjutkan');
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    expect(next.hitTestable(), findsOneWidget);
  });

  testWidgets(
    'live favorites load, add, edit, delete, and fill the destination',
    (tester) async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://fillbill.test/api/v1',
          enableLogging: false,
        ),
      );
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = DioClient(storageService: _FavoriteTestStorage());
      final rows = <Map<String, dynamic>>[
        {
          'id': 2,
          'provider_code': 'ovo',
          'customer_number': '081900000002',
          'label': 'Favorit pertama',
        },
        {
          'id': 1,
          'provider_code': 'dana',
          'customer_number': '081900000001',
          'label': 'Favorit kedua',
        },
      ];
      final mutations = <String>[];
      client.rawDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            Object? response;
            var statusCode = 200;
            if (request.path == '/auth/me') {
              response = {
                'success': true,
                'data': {'id': 42},
              };
            } else if (request.path == '/transactions') {
              response = {
                'success': true,
                'data': [
                  {
                    'id': 88,
                    'sku_code': 'DNAP25',
                    'product_name': 'DANA 25K',
                    'product_category_code': 'emoney',
                    'customer_number': '081900000003',
                    'amount_cents': 2500000,
                    'amount_display': 'Rp 25.000',
                    'sell_price_cents': 2600000,
                    'sell_price_display': 'Rp 26.000',
                    'status': 'success',
                  },
                ],
              };
            } else {
              expect(
                request.headers['Authorization'],
                'Bearer favorites-test-session',
              );
              if (request.method == 'GET') {
                expect(request.path, '/favorites');
                expect(request.queryParameters['service'], 'emoney');
                response = {
                  'success': true,
                  'data': rows,
                  'meta': {'last_page': 1},
                };
              } else {
                mutations.add('${request.method} ${request.path}');
                if (request.method == 'DELETE') {
                  rows.removeAt(0);
                  statusCode = 204;
                } else {
                  final data = request.data as Map<String, dynamic>;
                  expect(data['service'], 'emoney');
                  expect(data['provider_code'], 'dana');
                  expect(data['customer_number'], '081900000003');
                  final row = {'id': 3, ...data};
                  if (request.method == 'POST') {
                    rows.insert(0, row);
                    statusCode = 201;
                  } else {
                    rows[0] = row;
                  }
                  response = {'success': true, 'data': row};
                }
              }
            }
            handler.resolve(
              Response(
                requestOptions: request,
                data: response,
                statusCode: statusCode,
              ),
            );
          },
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const EmoneyTransactionScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      final catalog = _Catalog();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioClientProvider.overrideWithValue(client),
            secureStorageProvider.overrideWithValue(_FavoriteTestStorage()),
            productRepositoryProvider.overrideWithValue(catalog),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _pumpUntil(
        tester,
        () => find.text('Favorit kedua').evaluate().isNotEmpty,
      );

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      expect(find.text('Atur'), findsNothing);
      expect(find.text('Tambah Favorit'), findsNothing);

      // Star history item to add favorite via popup
      await tap(find.byIcon(Icons.star_outline_rounded).first);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nama favorit (opsional)'),
        'Tujuan baru',
      );
      await tap(find.text('Simpan'));
      await _pumpUntil(
        tester,
        () => find.text('Tujuan baru').evaluate().isNotEmpty,
      );
      expect(find.text('Tujuan baru'), findsOneWidget);

      // Unstar favorite to delete
      await tap(find.byTooltip('Hapus dari favorit').first);
      await tap(find.text('Hapus'));
      await _pumpUntil(
        tester,
        () =>
            mutations.length == 2 &&
            find.text('Favorit kedua').evaluate().isNotEmpty,
      );
      expect(find.text('Tujuan baru'), findsNothing);
      expect(mutations, [
        'POST /favorites',
        'DELETE /favorites/3',
      ]);

      await tester.tap(find.text('Favorit kedua'));
      await tester.pump();
      await _pumpUntil(tester, () => catalog.responses.isNotEmpty);
      catalog.responses.last.complete(_inquiry('081900000001'));
      await tester.pumpAndSettle();
      expect(find.text('Nominal Top Up'), findsWidgets);
      expect(find.text('Pelanggan Terverifikasi'), findsOneWidget);
      expect(find.textContaining('0819-0000-0001'), findsOneWidget);
    },
  );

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
      await tester.pump();
      expect(repo.requests.single, ('SBX-DANA-OPEN', '081900000001'));
      repo.responses.first.complete(_inquiry('081900000001'));
      await tester.pumpAndSettle();

      // Verified name appears in Step 2 header card
      expect(find.text('Pelanggan Terverifikasi'), findsOneWidget);
      expect(find.textContaining('0819-0000-0001'), findsOneWidget);

      await enter('9999');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      expect(find.textContaining('Minimal top up'), findsOneWidget);
      await enter('10000001');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      expect(find.textContaining('Maksimal top up'), findsOneWidget);
      for (final amount in ['10000', '10000000']) {
        await enter(amount);
        expect(tester.widget<ElevatedButton>(next).onPressed, isNotNull);
      }

      // Back to Step 1 keeps phone for editing; back to Step 0 & picking another wallet clears it
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '0819-0000-0001',
      );
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoney_wallet_shopeepay')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoney_wallet_dana')));
      await tester.pumpAndSettle();

      // Change phone -> triggers fresh inquiry on Step 1 -> Step 2
      await enter('081900000003');
      await tester.tap(next);
      await tester.pump();
      expect(repo.requests.last, ('SBX-DANA-OPEN', '081900000003'));
      repo.responses.last.complete(_inquiry('081900000003'));
      await tester.pumpAndSettle();

      await enter('23456');
      await tester.ensureVisible(next);
      await tester.tap(next);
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

Future<void> _pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 20 && !ready(); attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(ready(), isTrue);
  await tester.pumpAndSettle();
}

class _FavoriteTestStorage extends SecureStorageService {
  @override
  Future<String?> getAuthToken() async => 'favorites-test-session';
}
