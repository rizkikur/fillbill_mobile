import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../security/secure_storage_service.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorageService _storageService;
  final VoidCallback? onUnauthorized;

  AuthInterceptor(this._storageService, {this.onUnauthorized});

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['Accept'] = 'application/json';
    options.headers['Content-Type'] = 'application/json';

    final revision = AppConfig.mockupRevision;
    final token = await _storageService.getAuthToken();
    if (AppConfig.isMockupEnabled || revision != AppConfig.mockupRevision) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Mode aplikasi berubah. Silakan ulangi permintaan.',
        ),
      );
      return;
    }

    if (token != null &&
        token.isNotEmpty &&
        !token.startsWith('demo_token_') &&
        !token.startsWith('DEMO-SANCTUM-TOKEN-')) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      onUnauthorized?.call();
    }
    handler.next(err);
  }
}

typedef VoidCallback = void Function();
