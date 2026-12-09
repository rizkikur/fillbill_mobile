import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/features/auth/data/auth_repository.dart';
import 'package:fillbill_mobile/features/auth/domain/user_entity.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/favorites/data/favorite_repository.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_destination.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_service.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_providers.dart';
import 'package:fillbill_mobile/features/favorites/presentation/quick_favorite_chips_row.dart';
import 'package:fillbill_mobile/features/transactions/data/transaction_repository.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/transaction_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppConfig.initialize(AppConfig.dev());
    AppConfig.setMockupEnabled(false);
  });

  testWidgets('hides row completely when no favorites and no history exist', (
    tester,
  ) async {
    final fakeFavRepo = _FakeFavoriteRepository([]);
    final fakeTxRepo = _FakeTransactionRepository(const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoriteRepositoryProvider.overrideWithValue(fakeFavRepo),
          transactionRepositoryProvider.overrideWithValue(fakeTxRepo),
          authRepositoryProvider.overrideWithValue(_SignedIn()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: QuickFavoriteChipsRow(
              service: FavoriteService.pulsa,
              currentNumber: '',
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListView), findsNothing);
    expect(find.text('Tambah'), findsNothing);
  });

  testWidgets(
    'shows up to 2 history chips with outline star and popup adds favorite',
    (tester) async {
      final fakeFavRepo = _FakeFavoriteRepository([]);
      final fakeTxRepo = _FakeTransactionRepository([
        _tx(id: 1, category: 'pulsa', number: '081211110001'),
        _tx(id: 2, category: 'pulsa', number: '081211110002'),
        _tx(id: 3, category: 'pulsa', number: '081211110003'),
        _tx(id: 4, category: 'paket_data', number: '085699998888'),
      ]);

      String? selected;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            favoriteRepositoryProvider.overrideWithValue(fakeFavRepo),
            transactionRepositoryProvider.overrideWithValue(fakeTxRepo),
            authRepositoryProvider.overrideWithValue(_SignedIn()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: QuickFavoriteChipsRow(
                service: FavoriteService.pulsa,
                currentNumber: '',
                onSelected: (value) => selected = value,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rule 2: max 2 history chips for pulsa, no Tambah button
      expect(find.text('081211110001'), findsOneWidget);
      expect(find.text('081211110002'), findsOneWidget);
      expect(find.text('081211110003'), findsNothing);
      expect(find.text('085699998888'), findsNothing);
      expect(find.text('Tambah'), findsNothing);
      expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(2));

      // Tap body fills phone number
      await tester.tap(find.text('081211110001'));
      await tester.pump();
      expect(selected, '081211110001');

      // Tap outline star opens polished alias popup
      await tester.tap(find.byIcon(Icons.star_outline_rounded).first);
      await tester.pumpAndSettle();

      expect(find.text('Tambah Favorit'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama favorit (opsional)'),
        'Ibu',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Rule 3: now has 1 favorite (yellow star) + 1 latest remaining history
      expect(find.text('Ibu'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      expect(find.text('081211110002'), findsOneWidget);
      expect(find.text('081211110003'), findsNothing);
      expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    },
  );
}

TransactionEntity _tx({
  required int id,
  required String category,
  required String number,
}) => TransactionEntity(
  id: id,
  skuCode: category == 'pulsa' ? 'TSEL10' : 'DATA10',
  productName: category == 'pulsa' ? 'Telkomsel 10K' : 'Paket Data 10GB',
  productCategoryCode: category,
  customerNumber: number,
  amountCents: 1000000,
  amountDisplay: 'Rp 10.000',
  sellPriceCents: 1100000,
  sellPriceDisplay: 'Rp 11.000',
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
