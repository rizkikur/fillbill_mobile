import 'dart:async';

import 'package:fillbill_mobile/app/router.dart';
import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/data/auth_repository.dart';
import 'package:fillbill_mobile/features/auth/domain/user_entity.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/favorites/data/favorite_repository.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_destination.dart';
import 'package:fillbill_mobile/features/favorites/domain/favorite_service.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_number_form.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_numbers_screen.dart';
import 'package:fillbill_mobile/features/favorites/presentation/favorite_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('favorite service dropdown fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: FavoriteNumberForm(
            accountId: 7,
            initialService: FavoriteService.pulsa,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dropdown = find.byType(DropdownButtonFormField<FavoriteService>);
    final field = tester.getRect(dropdown);
    expect(field.width, lessThanOrEqualTo(240));
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    final option = find
        .widgetWithText(DropdownMenuItem<FavoriteService>, 'Paket Data')
        .hitTestable();
    final menuItem = tester.getRect(option);
    expect(menuItem.left, greaterThanOrEqualTo(field.left));
    expect(menuItem.right, lessThanOrEqualTo(field.right));
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(
      tester.state<FormFieldState<FavoriteService>>(dropdown).value,
      FavoriteService.data,
    );
  });

  testWidgets('Profil opens favorites and manages numbers by service', (
    tester,
  ) async {
    AppConfig.initialize(AppConfig.dev());
    final favorites = _FavoritesStore();
    tester.view.physicalSize = const Size(390, 884);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/profile');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_SignedIn()),
          secureStorageProvider.overrideWithValue(_ProfileStorage()),
          favoriteRepositoryProvider.overrideWithValue(favorites),
        ],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    expect(find.text('Tema Warna & Font Brand'), findsNothing);
    await tap(find.text('Nomor Favorit'));
    expect(find.widgetWithText(AppBar, 'Nomor Favorit'), findsOneWidget);
    expect(find.text('Nomor Pulsa'), findsOneWidget);
    expect(find.text('1 nomor'), findsOneWidget);

    final search = find.byType(TextField);
    await tester.enterText(search, '0819-0000');
    await tester.pumpAndSettle();
    expect(find.text('Nomor Pulsa'), findsOneWidget);
    await tester.enterText(search, 'tidak ada');
    await tester.pumpAndSettle();
    expect(find.text('Nomor favorit tidak ditemukan.'), findsOneWidget);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();

    await tap(find.text('Listrik PLN'));
    expect(find.text('Nomor Pulsa'), findsNothing);
    final emptyMessage = find.text('Belum ada nomor favorit.');
    expect(tester.widget<Text>(emptyMessage).textAlign, TextAlign.center);
    expect(
      find.text('Simpan nomor tujuan lewat tombol Tambah Nomor Favorit.'),
      findsOneWidget,
    );

    await tap(find.text('Tambah Nomor Favorit'));
    expect(find.text('ID Pelanggan PLN'), findsOneWidget);
    final meter = find.byType(TextField).first;
    await tester.enterText(meter, '123');
    await tap(find.text('Simpan Nomor Favorit'));
    expect(find.text('Masukkan nomor atau ID yang valid.'), findsOneWidget);
    await tester.enterText(meter, '01234567890');
    await tap(find.text('Rumah'));
    await tap(find.text('Simpan Nomor Favorit'));
    expect(
      favorites.rows['token_listrik']!.single.customerNumber,
      '01234567890',
    );
    expect(find.text('Rumah'), findsOneWidget);

    await tap(find.text('Rumah'));
    await tester.enterText(find.byType(TextField).last, 'Meter kantor');
    await tap(find.text('Simpan Nomor Favorit'));
    expect(find.text('Meter kantor'), findsOneWidget);

    await tap(find.byTooltip('Hapus Meter kantor'));
    await tap(find.text('Hapus'));
    expect(find.text('Belum ada nomor favorit.'), findsOneWidget);
    expect(favorites.rows['pulsa']!.single.label, 'Nomor Pulsa');
    await tap(find.byTooltip('Kembali'));
    expect(find.widgetWithText(AppBar, 'Akun & Pengaturan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('renders page one before loading more and searches later pages', (
    tester,
  ) async {
    AppConfig.initialize(AppConfig.dev());
    final firstPage = Completer<void>();
    final favorites = _FavoritesStore()..firstPage = firstPage.future;
    favorites.rows['pulsa'] = List.generate(
      41,
      (index) => FavoriteDestination(
        id: index + 1,
        service: FavoriteService.pulsa,
        customerNumber: (8190000000 + index).toString().padLeft(11, '0'),
        label: 'Tujuan ${index + 1}',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_SignedIn()),
          secureStorageProvider.overrideWithValue(_ProfileStorage()),
          favoriteRepositoryProvider.overrideWithValue(favorites),
        ],
        child: const MaterialApp(home: FavoriteNumbersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Daftar Tersimpan'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('Memuat daftar favorit'), findsOneWidget);
    expect(favorites.requestedPages, [1]);

    firstPage.complete();
    await tester.pumpAndSettle();
    expect(find.text('Tujuan 1'), findsOneWidget);
    expect(find.text('41 nomor'), findsOneWidget);
    expect(favorites.requestedPages, [1]);

    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.text('Tujuan 21'),
      320,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(favorites.requestedPages, [1, 2]);

    final search = find.byType(TextField);
    await tester.scrollUntilVisible(search, -320, scrollable: scrollable);
    await tester.enterText(search, 'tujuan 41');
    await tester.pumpAndSettle();
    expect(find.text('Tujuan 41').hitTestable(), findsOneWidget);
    expect(find.text('1 nomor'), findsOneWidget);
    expect(favorites.requestedPages, [1, 2, 3]);
  });
}

class _SignedIn implements AuthRepository {
  @override
  Future<UserEntity> checkSavedSession() async => const UserEntity(
    id: 7,
    name: 'Pengguna Uji',
    phone: '081900000001',
    role: 'user',
    tier: 'end_user',
    isVerified: true,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProfileStorage extends SecureStorageService {
  @override
  Future<bool> isBiometricEnabled() async => false;
}

class _FavoritesStore implements FavoriteRepository {
  Future<void>? firstPage;
  final requestedPages = <int>[];

  final rows = <String, List<FavoriteDestination>>{
    'pulsa': [
      const FavoriteDestination(
        id: 1,
        service: FavoriteService.pulsa,
        customerNumber: '081900000002',
        label: 'Nomor Pulsa',
      ),
    ],
  };

  @override
  Future<FavoritePage> loadPage({
    required int page,
    String? service,
    int perPage = 20,
  }) async {
    requestedPages.add(page);
    if (page == 1) await firstPage;
    final items = service == null
        ? rows.values.expand((items) => items).toList()
        : rows[service] ?? const <FavoriteDestination>[];
    return (
      items: items.skip((page - 1) * perPage).take(perPage).toList(),
      total: items.length,
      hasMore: page * perPage < items.length,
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
    final favorites = rows.putIfAbsent(service, () => []);
    favorites.removeWhere((favorite) => favorite.id == id);
    favorites.add(
      FavoriteDestination(
        id: id ?? 2,
        service: FavoriteService.fromCode(service),
        customerNumber: customerNumber,
        providerCode: providerCode,
        label: label,
      ),
    );
  }

  @override
  Future<void> delete(int id) async {
    for (final favorites in rows.values) {
      favorites.removeWhere((favorite) => favorite.id == id);
    }
  }
}
