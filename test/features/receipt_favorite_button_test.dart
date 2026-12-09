import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/features/auth/data/auth_repository.dart';
import 'package:fillbill_mobile/features/auth/domain/user_entity.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/favorites/data/favorite_repository.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_destination.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_service.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_providers.dart';
import 'package:fillbill_mobile/features/transactions/data/transaction_repository.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:fillbill_mobile/features/transactions/presentation/transaction_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppConfig.initialize(AppConfig.dev());
    AppConfig.setMockupEnabled(false);
  });

  testWidgets('shows 1-tap Simpan ke Favorit on success and saves without popup', (
    tester,
  ) async {
    final fakeFavRepo = _FakeFavoriteRepository([]);
    final tx = const TransactionEntity(
      id: 99,
      skuCode: 'TSEL10',
      productName: 'Telkomsel 10K',
      productCategoryCode: 'pulsa',
      customerNumber: '081234567890',
      amountCents: 1000000,
      amountDisplay: 'Rp 10.000',
      sellPriceCents: 1100000,
      sellPriceDisplay: 'Rp 11.000',
      status: 'success',
      serialNumber: 'SN-12345',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(fakeFavRepo),
          transactionRepositoryProvider.overrideWithValue(_FakeTxRepository()),
          authRepositoryProvider.overrideWithValue(_SignedIn()),
        ],
        child: MaterialApp(home: ReceiptScreen(transaction: tx)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final saveBtn = find.text('Simpan ke Favorit');
    expect(saveBtn, findsOneWidget);

    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(fakeFavRepo.items.length, 1);
    expect(fakeFavRepo.items.first.service, FavoriteService.pulsa);
    expect(fakeFavRepo.items.first.customerNumber, '081234567890');
    expect(fakeFavRepo.items.first.label, isNull);
    expect(find.text('Simpan ke Favorit'), findsNothing);
    expect(find.text('Nomor berhasil disimpan ke Favorit.'), findsOneWidget);
  });

  testWidgets('hides Simpan ke Favorit when number is already favorited', (
    tester,
  ) async {
    final fakeFavRepo = _FakeFavoriteRepository([
      const FavoriteDestination(
        id: 1,
        service: FavoriteService.ewallet,
        providerCode: 'gopay',
        customerNumber: '085612345678',
        label: 'GoPay Utama',
      ),
    ]);
    final tx = const TransactionEntity(
      id: 100,
      skuCode: 'GOPAY25',
      productName: 'GoPay 25K',
      productCategoryCode: 'emoney',
      customerNumber: '085612345678',
      amountCents: 2500000,
      amountDisplay: 'Rp 25.000',
      sellPriceCents: 2600000,
      sellPriceDisplay: 'Rp 26.000',
      status: 'success',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(fakeFavRepo),
          transactionRepositoryProvider.overrideWithValue(_FakeTxRepository()),
          authRepositoryProvider.overrideWithValue(_SignedIn()),
        ],
        child: MaterialApp(home: ReceiptScreen(transaction: tx)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Simpan ke Favorit'), findsNothing);
  });

  testWidgets('hides Simpan ke Favorit when transaction failed', (tester) async {
    final fakeFavRepo = _FakeFavoriteRepository([]);
    final tx = const TransactionEntity(
      id: 101,
      skuCode: 'TSEL10',
      productName: 'Telkomsel 10K',
      productCategoryCode: 'pulsa',
      customerNumber: '081234567890',
      amountCents: 1000000,
      amountDisplay: 'Rp 10.000',
      sellPriceCents: 1100000,
      sellPriceDisplay: 'Rp 11.000',
      status: 'failed',
      failureReason: 'Nomor tidak aktif',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(fakeFavRepo),
          transactionRepositoryProvider.overrideWithValue(_FakeTxRepository()),
          authRepositoryProvider.overrideWithValue(_SignedIn()),
        ],
        child: MaterialApp(home: ReceiptScreen(transaction: tx)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Simpan ke Favorit'), findsNothing);
  });
}

class _SignedIn implements AuthRepository {
  @override
  Future<UserEntity> checkSavedSession() async => const UserEntity(
    id: 7,
    name: 'Rizki',
    phone: '081200000001',
    role: 'user',
    tier: 'end_user',
    isVerified: true,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTxRepository implements TransactionRepository {
  @override
  Future<List<TransactionEntity>> getHistory({
    String? status,
    int page = 1,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFavoriteRepository implements FavoriteRepository {
  _FakeFavoriteRepository(this.items);

  final List<FavoriteDestination> items;
  int _nextId = 100;

  @override
  Future<FavoritePage> loadPage({
    required int page,
    int perPage = 20,
    String? service,
  }) async {
    final filtered = service == null
        ? items
        : items.where((item) => item.service?.code == service).toList();
    return (
      items: filtered,
      total: filtered.length,
      hasMore: false,
    );
  }

  @override
  Future<void> save({
    int? id,
    required String service,
    required String? providerCode,
    required String customerNumber,
    required String? label,
  }) async {
    items.add(
      FavoriteDestination(
        id: id ?? _nextId++,
        service: FavoriteService.fromCode(service),
        providerCode: providerCode,
        customerNumber: customerNumber,
        label: label,
      ),
    );
  }

  @override
  Future<void> delete(int id) async {
    items.removeWhere((item) => item.id == id);
  }
}
