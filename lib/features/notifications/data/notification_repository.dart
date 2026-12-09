import '../../../core/network/dio_client.dart';
import '../domain/app_notification.dart';

typedef NotificationSyncPage = ({
  List<AppNotification> items,
  int latestId,
  int unreadCount,
});

class NotificationRepository {
  final DioClient _client;

  const NotificationRepository(this._client);

  Future<NotificationSyncPage> fetchIncremental({
    int afterId = 0,
    int limit = 50,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/api/v1/notifications',
      queryParameters: {
        if (afterId > 0) 'after_id': afterId,
        'limit': limit,
      },
    );
    final body = response.data;
    final data = body != null && body['data'] is Map
        ? body['data'] as Map
        : const {};
    final rawItems = data['items'] is List ? data['items'] as List : const [];
    final items = rawItems
        .whereType<Map>()
        .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
    final latestId = (data['latest_id'] as num?)?.toInt() ?? afterId;
    final unreadCount = (data['unread_count'] as num?)?.toInt() ??
        items.where((i) => !i.isRead).length;

    return (
      items: items,
      latestId: latestId,
      unreadCount: unreadCount,
    );
  }

  Future<void> markAsRead(int id) async {
    await _client.post<Map<String, dynamic>>('/api/v1/notifications/$id/read');
  }

  Future<void> markAllAsRead() async {
    await _client.post<Map<String, dynamic>>('/api/v1/notifications/read-all');
  }
}
