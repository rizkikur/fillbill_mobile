import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/secure_storage_service.dart';
import '../domain/user_entity.dart';
import 'auth_remote_data_source.dart';

class AuthRepository {
  final AuthRemoteDataSource _remoteSource;
  final SecureStorageService _storageService;

  AuthRepository(this._remoteSource, this._storageService);

  Future<void> requestOtp({required String phone, required String purpose}) async {
    final response = await _remoteSource.requestOtp(phone: phone, purpose: purpose);
    if (!response.success) {
      throw AppException(message: response.message ?? 'Gagal meminta OTP.', code: response.errorCode);
    }
  }

  Future<UserEntity> register({
    required String phone,
    required String name,
    String? email,
  }) async {
    final res = await _remoteSource.register(phone: phone, name: name, email: email);
    return res.data!;
  }

  Future<UserEntity> verifyRegister({
    required String phone,
    required String code,
  }) async {
    final res = await _remoteSource.verifyRegister(phone: phone, code: code);
    final result = res.data!;
    if (!result.token.startsWith('demo_token_')) {
      await _storageService.saveAuthToken(result.token);
    }
    return result.user;
  }

  Future<UserEntity> loginOtp({
    required String phone,
    required String code,
  }) async {
    final res = await _remoteSource.loginOtp(phone: phone, code: code);
    final result = res.data!;
    if (!result.token.startsWith('demo_token_')) {
      await _storageService.saveAuthToken(result.token);
    }
    return result.user;
  }

  Future<UserEntity?> checkSavedSession() async {
    try {
      if (!AppConfig.isMockupEnabled) {
        final token = await _storageService.getAuthToken().timeout(
          SecureStorageService.startupTimeout,
        );
        if (token == null ||
            token.isEmpty ||
            token.startsWith('demo_token_') ||
            token.startsWith('DEMO-SANCTUM-TOKEN-')) {
          return null;
        }
      }

      final res = await _remoteSource.getProfile().timeout(
        Duration(milliseconds: AppConfig.instance.receiveTimeoutMs),
      );
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<void> setupPin({required String pin, required String pinConfirmation}) async {
    final response = await _remoteSource.setupPin(pin: pin, pinConfirmation: pinConfirmation);
    if (!response.success) {
      throw AppException(message: response.message ?? 'Gagal menyimpan PIN.', code: response.errorCode);
    }
  }

  Future<void> saveToken(String token) async {
    await _storageService.saveAuthToken(token);
  }

  Future<void> logout() async {
    if (AppConfig.isMockupEnabled) return;
    try {
      await _remoteSource.logout();
    } catch (_) {}
    await _storageService.clearAuthToken();
    await _storageService.clearEncryptedPin();
  }
}

