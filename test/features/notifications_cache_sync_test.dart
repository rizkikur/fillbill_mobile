import 'dart:async';

import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/network/dio_client.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/notifications/data/notification_local_store.dart';
import 'package:fillbill_mobile/features/notifications/data/notification_repository.dart';
import 'package:fillbill_mobile/features/notifications/domain/app_notification.dart';
import 'package:fillbill_mobile/features/notifications/presentation/notification_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryStorage extends SecureStorageService {
  final Map<String, String> data = {};

  @override
  Future<String?> readNotificationsCache(int accountId) async =>
      data['notifications_cache_v1_$accountId'];

  @override
  Future<void> saveNotificationsCache(int accountId, String value) async {
    data['notifications_cache_v1_$accountId'] = value;
  }

  @override
  Future<void> clearNotificationsCache(int accountId) async {
    data.remove('notifications_cache_v1_$accountId');
  }
}

class _FakeNotificationRepo extends NotificationRepository {
  _FakeNotificationRepo() : super(DioClient(storageService: _InMemoryStorage()));

  final List<int> requestedAfterIds = [];
  Completer<NotificationSyncPage>? nextFetch;
  bool markedAll = false;

  @override
  Future<NotificationSyncPage> fetchIncremental({
    int afterId = 0,
    int limit = 50,
  }) {
    requestedAfterIds.add(afterId);
    final completer = nextFetch ?? Completer<NotificationSyncPage>();
    nextFetch = completer;
    return completer.future;
  }

  @override
  Future<void> markAllAsRead() async {
    markedAll = true;
  }
}

void main() {
  AppConfig.initialize(AppConfig.dev());

  test('loads local cache immediately and syncs incrementally via after_id', () async {
    final storage = _InMemoryStorage();
    final store = NotificationLocalStore(storage);
    await store.save(
      42,
      [
        const AppNotification(
          id: 10,
          category: 'notification',
          type: 'transaction',
          title: 'Transaksi Lama',
          body: 'Sudah tersimpan lokal.',
          isRead: false,
        ),
      ],
      10,
    );

    final repo = _FakeNotificationRepo();
    final firstCompleter = Completer<NotificationSyncPage>();
    repo.nextFetch = firstCompleter;

    final notifier = NotificationFeedNotifier(
      accountId: 42,
      store: store,
      repository: repo,
    );

    // Wait for local store load microtask
    await Future<void>.delayed(Duration.zero);
    expect(notifier.state.items.map((e) => e.id), [10]);
    expect(notifier.state.latestId, 10);
    expect(repo.requestedAfterIds, [10]);

    // Complete incremental sync with new item id=11
    firstCompleter.complete((
      items: const [
        AppNotification(
          id: 11,
          category: 'message',
          type: 'promo',
          title: 'Promo Baru',
          body: 'Cashback tersedia.',
          isRead: false,
        ),
      ],
      latestId: 11,
      unreadCount: 2,
    ));
    await Future<void>.delayed(Duration.zero);

    expect(notifier.state.items.map((e) => e.id), [11, 10]);
    expect(notifier.state.latestId, 11);
    expect(notifier.state.unreadNotificationCount, 1);
    expect(notifier.state.unreadMessageCount, 1);

    // Verify persisted in local storage and markAllAsRead updates storage
    await notifier.markAllAsRead();
    expect(repo.markedAll, isTrue);
    expect(notifier.state.totalUnreadCount, 0);

    final reloaded = await store.load(42);
    expect(reloaded.latestId, 11);
    expect(reloaded.items.every((e) => e.isRead), isTrue);
  });
}
