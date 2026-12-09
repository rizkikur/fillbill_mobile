import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/notification_local_store.dart';
import '../data/notification_repository.dart';
import '../domain/app_notification.dart';

final notificationLocalStoreProvider = Provider<NotificationLocalStore>((ref) {
  return NotificationLocalStore(ref.watch(secureStorageProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(dioClientProvider));
});

class NotificationFeedState {
  final List<AppNotification> items;
  final int latestId;
  final bool isLoading;
  final bool isSyncing;
  final String? errorMessage;

  const NotificationFeedState({
    this.items = const [],
    this.latestId = 0,
    this.isLoading = false,
    this.isSyncing = false,
    this.errorMessage,
  });

  List<AppNotification> get notifications => items
      .where((item) => item.category == 'notification')
      .toList(growable: false);

  List<AppNotification> get messages =>
      items.where((item) => item.category == 'message').toList(growable: false);

  int get unreadNotificationCount =>
      notifications.where((item) => !item.isRead).length;

  int get unreadMessageCount => messages.where((item) => !item.isRead).length;

  int get totalUnreadCount => items.where((item) => !item.isRead).length;

  NotificationFeedState copyWith({
    List<AppNotification>? items,
    int? latestId,
    bool? isLoading,
    bool? isSyncing,
    String? errorMessage,
  }) {
    return NotificationFeedState(
      items: items ?? this.items,
      latestId: latestId ?? this.latestId,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      errorMessage: errorMessage,
    );
  }
}

final notificationFeedProvider = StateNotifierProvider.autoDispose
    .family<NotificationFeedNotifier, NotificationFeedState, int?>((
      ref,
      accountId,
    ) {
      ref.keepAlive();
      final isDemo = ref.watch(mockupModeProvider);
      return NotificationFeedNotifier(
        accountId: isDemo ? null : accountId,
        store: ref.watch(notificationLocalStoreProvider),
        repository: ref.watch(notificationRepositoryProvider),
      );
    });

class NotificationFeedNotifier extends StateNotifier<NotificationFeedState> {
  NotificationFeedNotifier({
    required int? accountId,
    required NotificationLocalStore store,
    required NotificationRepository repository,
  }) : _accountId = accountId,
       _store = store,
       _repository = repository,
       super(const NotificationFeedState()) {
    if (_accountId != null) {
      _bootstrap();
    }
  }

  final int? _accountId;
  final NotificationLocalStore _store;
  final NotificationRepository _repository;

  Future<void> _bootstrap() async {
    final accountId = _accountId;
    if (accountId == null || !mounted) return;

    state = state.copyWith(isLoading: true);
    final cached = await _store.load(accountId);
    if (!mounted) return;

    state = state.copyWith(
      items: cached.items,
      latestId: cached.latestId,
      isLoading: false,
    );

    await sync();
  }

  Future<void> sync({bool forceFull = false}) async {
    final accountId = _accountId;
    if (accountId == null || !mounted || state.isSyncing) return;

    final afterId = forceFull ? 0 : state.latestId;
    state = state.copyWith(isSyncing: true, errorMessage: null);
    try {
      final page = await _repository.fetchIncremental(afterId: afterId);
      if (!mounted) return;

      final mergedById = <int, AppNotification>{
        if (!forceFull)
          for (final existing in state.items) existing.id: existing,
      };
      for (final incoming in page.items) {
        mergedById[incoming.id] = incoming;
      }

      final sorted = mergedById.values.toList()
        ..sort((a, b) => b.id.compareTo(a.id));
      final capped = sorted
          .take(NotificationLocalStore.maxCachedItems)
          .toList(growable: false);
      final nextLatestId = math.max(
        afterId,
        math.max(
          page.latestId,
          capped.isNotEmpty ? capped.first.id : 0,
        ),
      );

      await _store.save(accountId, capped, nextLatestId);
      if (!mounted) return;

      state = state.copyWith(
        items: capped,
        latestId: nextLatestId,
        isSyncing: false,
        errorMessage: null,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(isSyncing: false);
    }
  }

  Future<void> markAsRead(int id) async {
    final accountId = _accountId;
    if (accountId == null) return;

    final updated = state.items
        .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
        .toList(growable: false);
    state = state.copyWith(items: updated);
    await _store.save(accountId, updated, state.latestId);

    try {
      await _repository.markAsRead(id);
    } catch (_) {
      // Optimistic local state stays cached; next full sync reconciles if needed.
    }
  }

  Future<void> markAllAsRead() async {
    final accountId = _accountId;
    if (accountId == null) return;

    final updated = state.items
        .map((item) => item.copyWith(isRead: true))
        .toList(growable: false);
    state = state.copyWith(items: updated);
    await _store.save(accountId, updated, state.latestId);

    try {
      await _repository.markAllAsRead();
    } catch (_) {
      // Optimistic local state stays cached.
    }
  }
}
