import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/brand_config.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_notifier.dart';

/// Splash Screen dengan tampilan branding polished, animasi transisi logo halus,
/// dan pengarah rute (dispatcher) otomatis berdasarkan status onboarding.
class SplashScreen extends ConsumerStatefulWidget {
  final SecureStorageService? storageService;

  const SplashScreen({super.key, this.storageService});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    // 1. Setup animasi logo (Scale & Fade)
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();

    // 2. Eksekusi logika dispatching setelah animasi mulai berjalan
    _dispatchRoute();
  }

  /// Mengevaluasi status lokal dan melakukan navigasi dengan durasi minimal 1.5 detik
  Future<void> _dispatchRoute() async {
    final stopwatch = Stopwatch()..start();

    final SecureStorageService storage =
        widget.storageService ?? ref.read(secureStorageProvider);
    String nextRoute = '/auth/phone';
    try {
      final isOnboardingCompleted = await storage
          .isOnboardingCompleted()
          .timeout(SecureStorageService.startupTimeout);
      if (!isOnboardingCompleted) {
        nextRoute = '/onboarding';
      } else if (mounted) {
        await ref.read(authNotifierProvider.notifier).initialSessionCheck;
        if (!mounted) return;
        if (ref.read(authNotifierProvider).status == AuthStatus.authenticated) {
          nextRoute = '/home';
        }
      }
    } catch (_) {
      debugPrint('Startup could not read onboarding status.');
    }

    // Pastikan splash tampil minimal 1.5 detik untuk estetika brand
    final elapsedMs = stopwatch.elapsedMilliseconds;
    if (elapsedMs < 1500) {
      await Future.delayed(Duration(milliseconds: 1500 - elapsedMs));
    }

    // Pastikan widget masih mounted sebelum navigasi via context
    if (!mounted) return;

    try {
      context.go(nextRoute);
    } catch (e) {
      debugPrint('Splash navigation: $e');
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brandFont = GoogleFonts.getFont(BrandConfig.fontFamily);
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: BrandConfig.primaryColor,
          body: SafeArea(
            minimum: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final logoSize = (constraints.maxHeight * 0.36)
                    .clamp(72.0, 224.0)
                    .toDouble();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: ScaleTransition(
                          key: const Key('splash_logo_scale'),
                          scale: _scaleAnimation,
                          child: FadeTransition(
                            key: const Key('splash_logo_fade'),
                            opacity: _fadeAnimation,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    BrandConfig.logoOnDarkAsset,
                                    key: const Key('splash_brand_mark'),
                                    width: logoSize,
                                    height: logoSize,
                                    excludeFromSemantics: true,
                                  ),
                                  Text(
                                    BrandConfig.appName,
                                    style: brandFont.copyWith(
                                      color: AppColors.textWhite,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    BrandConfig.appTagline,
                                    style: brandFont.copyWith(
                                      color: BrandConfig.accentMint,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: SizedBox(
                        width: 128,
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(6),
                          backgroundColor: Colors.white24,
                          color: BrandConfig.accentColor,
                          semanticsLabel: 'Memuat FillBill',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Versi 1.0.0',
                      textAlign: TextAlign.center,
                      style: brandFont.copyWith(
                        color: BrandConfig.accentMint,
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
