import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/storage_keys.dart';

class SecureStorageService {
  static const startupTimeout = Duration(seconds: 2);

  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  Future<void> saveAuthToken(String token) async {
    await _storage.write(key: StorageKeys.authToken, value: token);
  }

  Future<String?> getAuthToken() async {
    return await _storage.read(key: StorageKeys.authToken);
  }

  Future<void> clearAuthToken() async {
    await _storage.delete(key: StorageKeys.authToken);
  }

  Future<void> saveEncryptedPin(String pin) async {
    await _storage.write(key: StorageKeys.encryptedPin, value: pin);
  }

  Future<String?> getEncryptedPin() async {
    return await _storage.read(key: StorageKeys.encryptedPin);
  }

  Future<void> clearEncryptedPin() async {
    await _storage.delete(key: StorageKeys.encryptedPin);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(
      key: StorageKeys.biometricEnabled,
      value: enabled.toString(),
    );
  }

  Future<bool> isBiometricEnabled() async {
    final val = await _storage.read(key: StorageKeys.biometricEnabled);
    return val == 'true';
  }

  Future<void> setMockupEnabled(bool enabled) async {
    await _storage.write(
      key: StorageKeys.mockupEnabled,
      value: enabled.toString(),
    );
  }

  Future<bool?> isMockupEnabled() async {
    final val = await _storage.read(key: StorageKeys.mockupEnabled);
    if (val == null) return null;
    return val == 'true';
  }

  Future<void> setOnboardingCompleted(bool completed) async {
    await _storage.write(
      key: StorageKeys.onboardingCompleted,
      value: completed.toString(),
    );
  }

  Future<bool> isOnboardingCompleted() async {
    final val = await _storage.read(key: StorageKeys.onboardingCompleted);
    return val == 'true';
  }

  Future<void> clearOnboardingCompleted() async {
    await _storage.delete(key: StorageKeys.onboardingCompleted);
  }

  static const _paymentStorage = MethodChannel('fillbill/payment_recovery');
  bool get _usesAndroidPaymentStorage =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<String?> readPendingPayment(String scope) {
    if (_usesAndroidPaymentStorage) {
      return _paymentStorage.invokeMethod<String>('read', {'scope': scope});
    }
    return _storage.read(key: 'pending_payment_v1_$scope');
  }

  Future<void> savePendingPayment(String scope, String value) {
    if (_usesAndroidPaymentStorage) {
      return _paymentStorage.invokeMethod<void>('write', {
        'scope': scope,
        'value': value,
      });
    }
    return _storage.write(key: 'pending_payment_v1_$scope', value: value);
  }

  Future<void> clearPendingPayment(String scope) {
    if (_usesAndroidPaymentStorage) {
      return _paymentStorage.invokeMethod<void>('clear', {'scope': scope});
    }
    return _storage.delete(key: 'pending_payment_v1_$scope');
  }

  Future<String?> readNotificationsCache(int accountId) {
    return _storage.read(key: 'notifications_cache_v1_$accountId');
  }

  Future<void> saveNotificationsCache(int accountId, String value) {
    return _storage.write(
      key: 'notifications_cache_v1_$accountId',
      value: value,
    );
  }

  Future<void> clearNotificationsCache(int accountId) {
    return _storage.delete(key: 'notifications_cache_v1_$accountId');
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
