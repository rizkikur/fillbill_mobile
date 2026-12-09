import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/features/auth/data/auth_repository.dart';
import 'package:fillbill_mobile/features/auth/domain/user_entity.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/favorites/data/favorite_repository.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_destination.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_service.dart';
import 'package:fillbill_mobile/features/favorites/presentation/ewallet_favorites_section.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_providers.dart';
import 'package:fillbill_mobile/features/transactions/data/transaction_repository.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/transaction_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const providers = {
    'shopeepay': 'ShopeePay',
    'linkaja': 'LinkAja!',
    'dana': 'DANA',
    'gopay': 'GoPay',
    'ovo': 'OVO',
  };

  setUp(() {
    AppConfig.initialize(AppConfig.dev());
    AppConfig.setMockupEnabled(false);
  });

  testWidgets('hides section when no favorites and no ewallet history exist', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(_FakeFavoriteRepository([])),
          transactionRepositoryProvider.overrideWithValue(
            _FakeTransactionRepository(const []),
          ),
          authRepositoryProvider.overrideWithValue(_SignedIn()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                EwalletFavoritesSection(
                  providers: providers,
                  onSelected: (_, __) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Atur'), findsNothing);
    expect(find.text('Tambah Favorit'), findsNothing);
    expect(find.text('Daftar Favorit'), findsNothing);
    expect(find.text('Terakhir Top Up'), findsNothing);
  });

  testWidgets(
    'shows up to 2 vertical history items with star popup and transitions to 1 history + favorites',
    (tester) async {
      final favRepo = _FakeFavoriteRepository([]);
      final txRepo = _FakeTransactionRepository([
        _tx(id: 1, sku: 'GOPAY25', name: 'GoPay 25K', number: '081200000001'),
        _tx(id: 2, sku: 'DANA50', name: 'DANA 50K', number: '081200000002'),
        _tx(id: 3, sku: 'OVO20', name: 'OVO 20K', number: '081200000003'),
      ]);

      String? selectedProvider;
      String? selectedNumber;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            favoriteRepositoryProvider.overrideWithValue(favRepo),
            transactionRepositoryProvider.overrideWithValue(txRepo),
            authRepositoryProvider.overrideWithValue(_SignedIn()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  EwalletFavoritesSection(
                    providers: providers,
                    onSelected: (provider, number) {
                      selectedProvider = provider;
                      selectedNumber = number;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // No Atur / Tambah Favorit buttons
      expect(find.text('Atur'), findsNothing);
      expect(find.text('Tambah Favorit'), findsNothing);

      // Up to 2 history items shown vertically
      expect(find.text('081200000001'), findsOneWidget);
      expect(find.text('081200000002'), findsOneWidget);
      expect(find.text('081200000003'), findsNothing);
      expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(2));

      // Tap card body selects provider and number
      await tester.tap(find.text('081200000001'));
      await tester.pump();
      expect(selectedProvider, 'gopay');
      expect(selectedNumber, '081200000001');

      // Tap outline star opens popup with provider & number prefilled
      await tester.tap(find.byIcon(Icons.star_outline_rounded).first);
      await tester.pumpAndSettle();

      expect(find.text('Tambah Favorit'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama favorit (opsional)'),
        'GoPay Utama',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Now shows 1 favorite (yellow star) + 1 remaining history (outline star)
      expect(find.text('GoPay Utama'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      expect(find.text('081200000002'), findsOneWidget);
      expect(find.text('081200000003'), findsNothing);
      expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    },
  );
}

TransactionEntity _tx({
  required int id,
  required String sku,
  required String name,
  required String number,
}) => TransactionEntity(
  id: id,
  skuCode: sku,
  productName: name,
  productCategoryCode: 'emoney',
  customerNumber: number,
  amountCents: 2500000,
  amountDisplay: 'Rp 25.000',
  sellPriceCents: 2600000,
  sellPriceDisplay: 'Rp 26.000',
  status: 'success',
);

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

class _FakeTransactionRepository implements TransactionRepository {
  _FakeTransactionRepository(this.items);

  final List<TransactionEntity> items;

  @override
  Future<List<TransactionEntity>> getHistory({
    String? status,
    int page = 1,
  }) async => items;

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
