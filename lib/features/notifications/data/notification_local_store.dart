import 'dart:convert';

import '../../../core/security/secure_storage_service.dart';
import '../domain/app_notification.dart';

typedef CachedNotificationFeed = ({
  List<AppNotification> items,
  int latestId,
});

/// Persists up to [maxCachedItems] notifications per accountId in local storage.
class NotificationLocalStore {
  static const int maxCachedItems = 50;

  final SecureStorageService _storage;

  const NotificationLocalStore(this._storage);

  Future<CachedNotificationFeed> load(int accountId) async {
    try {
      final raw = await _storage.readNotificationsCache(accountId);
      if (raw == null || raw.isEmpty) {
        return (items: const <AppNotification>[], latestId: 0);
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return (items: const <AppNotification>[], latestId: 0);
      }
      final latestId = (decoded['latest_id'] as num?)?.toInt() ?? 0;
      final rawItems = decoded['items'];
      if (rawItems is! List) {
        return (items: const <AppNotification>[], latestId: latestId);
      }
      final items = rawItems
          .whereType<Map>()
          .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
      return (items: items, latestId: latestId);
    } catch (_) {
      return (items: const <AppNotification>[], latestId: 0);
    }
  }

  Future<void> save(
    int accountId,
    List<AppNotification> items,
    int latestId,
  ) async {
    final capped = items.take(maxCachedItems).toList(growable: false);
    final payload = jsonEncode({
      'latest_id': latestId,
      'items': capped.map((item) => item.toJson()).toList(growable: false),
    });
    await _storage.saveNotificationsCache(accountId, payload);
  }

  Future<void> clear(int accountId) => _storage.clearNotificationsCache(accountId);
}
