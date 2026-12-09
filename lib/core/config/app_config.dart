import 'package:flutter/foundation.dart';
import '../security/secure_storage_service.dart';

enum AppEnvironment { dev, staging, prod }

class AppConfig {
  final AppEnvironment environment;
  final String apiBaseUrl;
  final int connectTimeoutMs;
  final int receiveTimeoutMs;
  final bool enableLogging;
  bool enableAutoMockup;

  AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    this.connectTimeoutMs = 15000,
    this.receiveTimeoutMs = 15000,
    this.enableLogging = true,
    this.enableAutoMockup = false,
  });

  static late AppConfig _instance;
  static AppConfig get instance => _instance;

  /// Global Debug-only flag for local mock fixtures. Profile/Release always use the backend.
  static bool get isMockupEnabled =>
      isMockupAllowed && _instance.enableAutoMockup;

  /// Mock data must never be available in profile or release builds.
  static bool get isMockupAllowed => kDebugMode;

  static int _mockupRevision = 0;
  static int get mockupRevision => _mockupRevision;

  static void setMockupEnabled(bool value) {
    value = isMockupAllowed && value;
    if (isMockupEnabled == value) return;
    _mockupRevision++;
    _instance.enableAutoMockup = value;
  }

  static Future<void> loadSavedMockupPreference(
    SecureStorageService storage,
  ) async {
    try {
      if (!isMockupAllowed) {
        setMockupEnabled(false);
        await storage
            .setMockupEnabled(false)
            .timeout(SecureStorageService.startupTimeout);
        return;
      }

      final saved = await storage.isMockupEnabled().timeout(
        SecureStorageService.startupTimeout,
      );
      if (saved != null) {
        setMockupEnabled(saved);
      }
    } catch (_) {
      debugPrint('Startup could not access the saved demo preference.');
    }
  }

  static void initialize(AppConfig config) {
    _instance = config;
  }

  static AppConfig dev() {
    if (!kDebugMode) {
      throw StateError(
          'Development configuration is available in Debug builds only.');
    }

    // Pada Android Emulator, 10.0.2.2 adalah loopback ke host development machine.
    // Pada Web browser, gunakan localhost:8000 agar origin konsisten dengan http://localhost:<port>.
    // Pada Windows Desktop, 127.0.0.1:8000.
    final String defaultHost;
    if (kIsWeb) {
      defaultHost = 'http://localhost:8000/api/v1';
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      defaultHost = 'http://10.0.2.2:8000/api/v1';
    } else {
      defaultHost = 'http://127.0.0.1:8000/api/v1';
    }

    return AppConfig(
      environment: AppEnvironment.dev,
      apiBaseUrl:
          const String.fromEnvironment('API_BASE_URL', defaultValue: '') != ''
              ? const String.fromEnvironment('API_BASE_URL')
              : defaultHost,
      connectTimeoutMs: 15000,
      receiveTimeoutMs: 15000,
      enableLogging: true,
      enableAutoMockup:
          const bool.fromEnvironment('ENABLE_MOCKUP', defaultValue: false),
    );
  }

  static AppConfig prod() {
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.path.replaceFirst(RegExp(r'/$'), '') != '/api/v1') {
      throw StateError(
        'Production requires an HTTPS API_BASE_URL ending in /api/v1, '
        'for example https://api.example.id/api/v1.',
      );
    }

    return AppConfig(
      environment: AppEnvironment.prod,
      apiBaseUrl: apiBaseUrl,
      enableLogging: false,
      enableAutoMockup: false,
    );
  }
}
