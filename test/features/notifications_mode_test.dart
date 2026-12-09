import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/config/mockup_provider.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/home/presentation/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _MemoryPreferenceStorage extends SecureStorageService {
  @override
  Future<void> setMockupEnabled(bool enabled) async {}

  @override
  Future<String?> getAuthToken() async => null;
}

void main() {
  testWidgets('live inbox displays only live empty states after leaving demo', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    AppConfig.initialize(
      AppConfig(
        environment: AppEnvironment.dev,
        apiBaseUrl: 'http://localhost:8001/api/v1',
        enableAutoMockup: true,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        secureStorageProvider.overrideWithValue(_MemoryPreferenceStorage()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    expect(find.text('Top Up Saldo Diterima'), findsOneWidget);
    expect(find.text('Tandai Dibaca'), findsOneWidget);
    await tester.tap(find.text('Pesan (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Cashback 10% Saldo Deposit'), findsOneWidget);

    await container.read(mockupModeProvider.notifier).setEnabled(false);
    await tester.pumpAndSettle();
    expect(find.text('Kotak masuk pesan belum tersedia'), findsOneWidget);
    expect(find.text('Cashback 10% Saldo Deposit'), findsNothing);
    expect(find.text('Pesan (3)'), findsNothing);

    await tester.tap(find.text('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi transaksi belum tersedia'), findsOneWidget);
    expect(find.text('Top Up Saldo Diterima'), findsNothing);
    expect(find.text('Tandai Dibaca'), findsNothing);
  });
}
