import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_notifier.dart';
import '../data/favorite_repository.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  return FavoriteRepository(ref.watch(dioClientProvider));
});

final favoriteFeedProvider = StateNotifierProvider.autoDispose
    .family<FavoriteFeed, FavoriteFeedState, (int, FavoriteService?)>((
      ref,
      scope,
    ) {
      ref.keepAlive();
      return FavoriteFeed(ref.watch(favoriteRepositoryProvider), scope.$2);
    });

void refreshFavorites(WidgetRef ref, int accountId, FavoriteService? service) {
  ref.invalidate(favoriteFeedProvider((accountId, null)));
  if (service != null) {
    ref.invalidate(favoriteFeedProvider((accountId, service)));
  }
}

typedef FavoriteFeedState = ({
  List<FavoriteDestination> items,
  int? total,
  bool hasMore,
  bool isLoading,
  bool hasError,
});

class FavoriteFeed extends StateNotifier<FavoriteFeedState> {
  FavoriteFeed(this._repository, this._service)
    : super((
        items: const [],
        total: null,
        hasMore: true,
        isLoading: false,
        hasError: false,
      )) {
    loadNextPage();
  }

  final FavoriteRepository _repository;
  final FavoriteService? _service;
  final _items = <int, FavoriteDestination>{};
  int _nextPage = 1;

  Future<void> loadNextPage() async {
    if (!mounted || state.isLoading || !state.hasMore) return;
    state = (
      items: state.items,
      total: state.total,
      hasMore: true,
      isLoading: true,
      hasError: false,
    );

    try {
      final page = await _repository.loadPage(
        page: _nextPage,
        service: _service?.code,
      );
      if (!mounted) return;
      for (final favorite in page.items) {
        _items[favorite.id] = favorite;
      }
      _nextPage++;
      state = (
        items: _items.values.toList(growable: false),
        total: page.total,
        hasMore: page.hasMore,
        isLoading: false,
        hasError: false,
      );
    } catch (_) {
      if (!mounted) return;
      state = (
        items: state.items,
        total: state.total,
        hasMore: true,
        isLoading: false,
        hasError: true,
      );
    }
  }
}
