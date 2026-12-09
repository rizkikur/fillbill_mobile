import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fillbill_mobile/app/app.dart';
import 'package:fillbill_mobile/app/router.dart';
import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/auth/presentation/phone_input_screen.dart';
import 'package:fillbill_mobile/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fillbill_mobile/features/splash/presentation/splash_screen.dart';
import 'package:google_fonts/google_fonts.dart';

class _StartupStorage extends SecureStorageService {
  _StartupStorage({this.unavailable = false, this.stalled = false});

  final bool unavailable;
  final bool stalled;

  @override
  Future<bool> isOnboardingCompleted() async {
    if (stalled) return Completer<bool>().future;
    if (unavailable) throw StateError('Storage unavailable');
    return false;
  }

  @override
  Future<bool?> isMockupEnabled() async {
    if (unavailable) throw StateError('Storage unavailable');
    return null;
  }

  @override
  Future<String?> getAuthToken() async {
    if (unavailable) throw StateError('Storage unavailable');
    return null;
  }
}

Future<void> _openApp(WidgetTester tester, SecureStorageService storage) async {
  appRouter.go('/splash');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [secureStorageProvider.overrideWithValue(storage)],
      child: const FillBillApp(),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    AppConfig.initialize(
      AppConfig(
        environment: AppEnvironment.dev,
        apiBaseUrl: 'http://localhost:8001/api/v1',
      ),
    );
  });

  testWidgets('FillBillApp smoke test', (WidgetTester tester) async {
    await _openApp(tester, _StartupStorage());

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('secure storage failure routes to sign-in', (tester) async {
    await _openApp(tester, _StartupStorage(unavailable: true));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    final phoneScreen = find.byType(PhoneInputScreen);
    expect(phoneScreen, findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(phoneScreen));
    expect(
      container.read(authNotifierProvider).status,
      AuthStatus.unauthenticated,
    );
  });

  testWidgets('startup proceeds when the onboarding read stalls', (
    tester,
  ) async {
    await _openApp(tester, _StartupStorage(stalled: true));
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(SecureStorageService.startupTimeout);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(PhoneInputScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  test('unreadable demo preference does not interrupt startup', () async {
    await AppConfig.loadSavedMockupPreference(
      _StartupStorage(unavailable: true),
    );
    expect(AppConfig.isMockupEnabled, isFalse);
  });
}
