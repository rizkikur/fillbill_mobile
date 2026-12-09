import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/config/mockup_provider.dart';
import 'package:fillbill_mobile/core/errors/app_exception.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:fillbill_mobile/features/products/presentation/pln_transaction_screen.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/products/data/product_remote_data_source.dart';

import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:go_router/go_router.dart';

class MockSuccessProductRepo extends ProductRepository {
  MockSuccessProductRepo() : super(_DummyRemoteSource());

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    return [
      const ProductEntity(
        id: 1,
        skuCode: 'PLN20',
        name: 'PLN Token Rp 20.000',
        description: 'Token 20rb',
        productType: 'prepaid',
        categoryCode: 'token_listrik',
        sellPriceCents: 2050000,
        sellPriceDisplay: 'Rp 20.500',
        provider: 'PLN',
        isActive: true,
      ),
    ];
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) async {
    return {
      'id': 777,
      'customer_number': customerNumber,
      'customer_name': 'MAHAYANA GARBILEKA 01',
      'tariff_power': 'R1 / 2200 VA',
      'amount': 2100000,
    };
  }
}

class MockFailingProductRepo extends ProductRepository {
  MockFailingProductRepo() : super(_DummyRemoteSource());

  int attemptCount = 0;

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    return [
      const ProductEntity(
        id: 1,
        skuCode: 'PLN20',
        name: 'PLN Token Rp 20.000',
        description: 'Token 20rb',
        productType: 'prepaid',
        categoryCode: 'token_listrik',
        sellPriceCents: 2050000,
        sellPriceDisplay: 'Rp 20.500',
        provider: 'PLN',
        isActive: true,
      ),
    ];
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) async {
    attemptCount++;
    throw AppException(
      message: 'Inquiry PLN gagal [RC: 007]: Gagal - Nomor tidak ditemukan',
      statusCode: 422,
    );
  }
}

class MockNetworkErrorProductRepo extends ProductRepository {
  MockNetworkErrorProductRepo() : super(_DummyRemoteSource());

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    return [
      const ProductEntity(
        id: 1,
        skuCode: 'PLN20',
        name: 'PLN Token Rp 20.000',
        description: 'Token 20rb',
        productType: 'prepaid',
        categoryCode: 'token_listrik',
        sellPriceCents: 2050000,
        sellPriceDisplay: 'Rp 20.500',
        provider: 'PLN',
        isActive: true,
      ),
    ];
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) async {
    throw AppException.network();
  }
}

class _DummyRemoteSource implements ProductRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DummySecureStorage implements SecureStorageService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<bool?> isMockupEnabled() async => null;
}

class FixedMockupNotifier extends MockupModeNotifier {
  FixedMockupNotifier(bool initial) : super(_DummySecureStorage()) {
    state = initial;
  }
}

class _ControlledInquiryRepo extends MockSuccessProductRepo {
  final response = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) => response.future;
}

class _EmptyCatalogRepo extends MockSuccessProductRepo {
  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async => [];
}

class _PostpaidRepo extends MockSuccessProductRepo {
  final bool expired;

  _PostpaidRepo({this.expired = false});

  @override
  Future<List<ProductEntity>> getProducts({
    String? category,
    String? provider,
    String? type,
  }) async {
    if (category != 'tagihan_listrik' || type != 'postpaid') return [];
    return [
      ProductEntity.fromJson({
        'sku_code': 'PLN-SBX-TAGIHAN',
        'name': 'PLN Pascabayar Sandbox',
        'product_type': 'postpaid',
      }),
    ];
  }

  @override
  Future<Map<String, dynamic>> inquireProduct({
    required String skuCode,
    required String customerNumber,
  }) async {
    expect(skuCode, 'PLN-SBX-TAGIHAN');
    return {
      'id': 19,
      'customer_number': customerNumber,
      'customer_name': 'Pelanggan Uji',
      'amount': 24580000,
      'admin_fee': 250000,
      'total_amount': 24830000,
      'expires_at': DateTime.now()
          .add(Duration(minutes: expired ? -1 : 10))
          .toIso8601String(),
    };
  }
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    AppConfig.initialize(AppConfig.dev());
    AppConfig.setMockupEnabled(false);
  });

  group(
    'PLN Token Flow (Validasi Input -> Tampil Produk -> Inq -> Popup Konfirmasi)',
    () {
      testWidgets('1. Sebelum nomor 11-12 digit diinput, produk belum muncul', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mockupModeProvider.overrideWith(
                (ref) => FixedMockupNotifier(false),
              ),
              productRepositoryProvider.overrideWithValue(
                MockSuccessProductRepo(),
              ),
            ],
            child: const MaterialApp(
              home: PlnTransactionScreen(initialType: 'token'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Placeholder instruksi harus muncul
        expect(find.text('Masukkan Nomor Meter / IDPEL'), findsOneWidget);
        // Grid produk TIDAK boleh muncul
        expect(find.text('PLN Token Rp 20.000'), findsNothing);
        expect(find.text('Pilih Nominal Token'), findsNothing);
      });

      testWidgets('2. Setelah nomor 11 digit valid diinput, produk muncul', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mockupModeProvider.overrideWith(
                (ref) => FixedMockupNotifier(false),
              ),
              productRepositoryProvider.overrideWithValue(
                MockSuccessProductRepo(),
              ),
            ],
            child: const MaterialApp(
              home: PlnTransactionScreen(initialType: 'token'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Input nomor meter 11 digit valid
        final textFieldFinder = find.byType(TextField);
        await tester.enterText(textFieldFinder, '12000000001');
        await tester.pumpAndSettle();

        // Sekarang pilihan produk harus muncul
        expect(find.text('Pilih Nominal Token'), findsOneWidget);
        expect(find.text('PLN Token Rp 20.000'), findsOneWidget);
      });

      testWidgets(
        '3. Klik nominal -> Inq Sukses -> Tampil POPUP (Bottom Sheet) Data Pelanggan & Bayar',
        (tester) async {
          tester.view.physicalSize = const Size(800, 1200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                mockupModeProvider.overrideWith(
                  (ref) => FixedMockupNotifier(false),
                ),
                productRepositoryProvider.overrideWithValue(
                  MockSuccessProductRepo(),
                ),
              ],
              child: const MaterialApp(
                home: PlnTransactionScreen(initialType: 'token'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Input 11 digit valid
          final textFieldFinder = find.byType(TextField);
          await tester.enterText(textFieldFinder, '12000000001');
          await tester.pumpAndSettle();

          // Klik token nominal
          final tokenChipFinder = find.text('PLN Token Rp 20.000');
          expect(tokenChipFinder, findsOneWidget);
          await tester.tap(tokenChipFinder);
          await tester.pumpAndSettle();

          // POPUP Modal Bottom Sheet harus muncul dengan data pelanggan & rincian pembayaran
          expect(find.text('Konfirmasi Pembelian Token'), findsOneWidget);
          expect(find.text('DATA PELANGGAN PLN'), findsOneWidget);
          expect(find.text('MAHAYANA GARBILEKA 01'), findsOneWidget);
          expect(find.text('R1 / 2200 VA'), findsOneWidget);
          expect(find.text('RINCIAN PEMBAYARAN'), findsOneWidget);
          expect(find.text('Bayar Sekarang'), findsOneWidget);
        },
      );

      testWidgets(
        '4. Gagal cek nomor menampilkan alasan dan opsi coba lagi di konfirmasi',
        (tester) async {
          _useTallViewport(tester);
          final repo = MockFailingProductRepo();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                mockupModeProvider.overrideWith(
                  (ref) => FixedMockupNotifier(false),
                ),
                productRepositoryProvider.overrideWithValue(repo),
              ],
              child: const MaterialApp(
                home: PlnTransactionScreen(initialType: 'token'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Input 11 digit
          final textFieldFinder = find.byType(TextField);
          await tester.enterText(textFieldFinder, '12000000000');
          await tester.pumpAndSettle();

          // Klik token nominal
          final tokenChipFinder = find.text('PLN Token Rp 20.000');
          await tester.tap(tokenChipFinder);
          await tester.pumpAndSettle();

          expect(find.text('Konfirmasi Pembelian Token'), findsOneWidget);
          expect(find.textContaining('Nomor tidak ditemukan'), findsOneWidget);
          expect(
            tester
                .widget<ElevatedButton>(
                  find.widgetWithText(ElevatedButton, 'Bayar Sekarang'),
                )
                .onPressed,
            isNull,
          );
          await tester.tap(find.text('Coba lagi'));
          await tester.pumpAndSettle();
          expect(repo.attemptCount, 2);
        },
      );
    },
  );

  testWidgets('katalog live kosong tidak menampilkan nominal demo', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productRepositoryProvider.overrideWithValue(_EmptyCatalogRepo()),
        ],
        child: const MaterialApp(home: PlnTransactionScreen()),
      ),
    );
    await tester.enterText(find.byType(TextField), '12000000001');
    await tester.pumpAndSettle();

    expect(find.text('Katalog token PLN belum tersedia.'), findsOneWidget);
    expect(find.text('PLN Token Rp 20.000'), findsNothing);
  });

  testWidgets('konfirmasi langsung tampil saat data pelanggan masih dimuat', (
    tester,
  ) async {
    _useTallViewport(tester);
    final repo = _ControlledInquiryRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [productRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: PlnTransactionScreen()),
      ),
    );
    await tester.enterText(find.byType(TextField), '12000000001');
    await tester.pumpAndSettle();
    await tester.tap(find.text('PLN Token Rp 20.000'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final pay = find.widgetWithText(ElevatedButton, 'Bayar Sekarang');
    expect(find.text('Konfirmasi Pembelian Token'), findsOneWidget);
    expect(find.text('Memeriksa data pelanggan PLN...'), findsOneWidget);
    expect(find.text('RINCIAN PEMBAYARAN'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNull);

    repo.response.complete({
      'id': 17,
      'customer_number': '12000000001',
      'customer_name': 'Pelanggan Uji',
    });
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Pembelian Token'), findsOneWidget);
    expect(find.text('Pelanggan Uji'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNotNull);
  });

  testWidgets(
    'respons lama diabaikan setelah konfirmasi ditutup dan nomor berubah',
    (tester) async {
      _useTallViewport(tester);
      final repo = _ControlledInquiryRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [productRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: PlnTransactionScreen()),
        ),
      );
      await tester.enterText(find.byType(TextField), '12000000001');
      await tester.pumpAndSettle();
      await tester.tap(find.text('PLN Token Rp 20.000'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '12000000002');
      repo.response.complete({
        'id': 17,
        'customer_number': '12000000001',
        'customer_name': 'Pelanggan Lama',
      });
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Pembelian Token'), findsNothing);
      expect(find.text('Pelanggan Lama'), findsNothing);
    },
  );

  testWidgets(
    'pascabayar meneruskan nominal tagihan dan menampilkan total dengan admin',
    (tester) async {
      _useTallViewport(tester);
      ReceiptArgs? payment;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const PlnTransactionScreen(initialType: 'tagihan'),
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
          overrides: [
            productRepositoryProvider.overrideWithValue(_PostpaidRepo()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      final input = find.byType(TextField);
      await tester.enterText(input, '12000000');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Cek Tagihan Listrik'),
            )
            .onPressed,
        isNull,
      );

      await tester.enterText(input, '12000000001');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cek Tagihan Listrik'));
      await tester.pumpAndSettle();
      expect(find.text('Rp. 248.300'), findsOneWidget);

      final pay = find.text('Bayar Tagihan Sekarang');
      await tester.ensureVisible(pay);
      await tester.tap(pay);
      await tester.pumpAndSettle();
      for (final digit in '123456'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(payment?.inquiryId, 19);
      expect(payment?.transaction.skuCode, 'PLN-SBX-TAGIHAN');
      expect(payment?.amount, 24580000);
      expect(payment?.transaction.sellPriceCents, 24830000);
      expect(payment?.transaction.customerNumber, '12000000001');
    },
  );

  testWidgets('inquiry kedaluwarsa meminta cek ulang sebelum PIN', (
    tester,
  ) async {
    _useTallViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productRepositoryProvider.overrideWithValue(
            _PostpaidRepo(expired: true),
          ),
        ],
        child: const MaterialApp(
          home: PlnTransactionScreen(initialType: 'tagihan'),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '12000000001');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cek Tagihan Listrik'));
    await tester.pumpAndSettle();

    final pay = find.text('Bayar Tagihan Sekarang');
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(
      find.text('Inquiry sudah kedaluwarsa. Silakan cek ulang.'),
      findsOneWidget,
    );
    expect(find.text('Masukkan PIN Transaksi'), findsNothing);
  });
}
