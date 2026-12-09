import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/home/presentation/home_screen.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingRepository implements ProductRepository {
  int dashboardRequests = 0;

  @override
  Future<HomeDashboardData> getHomeDashboard() async {
    dashboardRequests++;
    return const HomeDashboardData(
      balanceCents: 1000000,
      balanceDisplay: 'Rp 10.000',
      categories: [],
      recentTransactions: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptySessionStorage extends SecureStorageService {
  @override
  Future<String?> getAuthToken() async => null;
}

void main() {
  testWidgets('loads Home once and reloads it on pull-to-refresh', (
    tester,
  ) async {
    AppConfig.initialize(AppConfig.dev());
    AppConfig.setMockupEnabled(false);
    final repository = _CountingRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageProvider.overrideWithValue(_EmptySessionStorage()),
          productRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.dashboardRequests, 1);
    expect(find.text('Rp. 10.000'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();

    expect(repository.dashboardRequests, 2);
  });
}
