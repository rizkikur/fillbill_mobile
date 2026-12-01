import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/presentation/auth_notifier.dart';
import '../security/secure_storage_service.dart';
import 'app_config.dart';

final mockupModeProvider = StateNotifierProvider<MockupModeNotifier, bool>((
  ref,
) {
  final storage = ref.watch(secureStorageProvider);
  return MockupModeNotifier(storage);
});

class MockupModeNotifier extends StateNotifier<bool> {
  final SecureStorageService _storage;

  Future<void> _pendingWrite = Future<void>.value();

  MockupModeNotifier(this._storage) : super(AppConfig.isMockupEnabled);

  Future<void> setEnabled(bool value) {
    value = AppConfig.isMockupAllowed && value;
    AppConfig.setMockupEnabled(value);
    state = value;
    final write = _pendingWrite.then((_) => _storage.setMockupEnabled(value));
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
