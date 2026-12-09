import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../../transactions/domain/transaction_entity.dart';
import '../../transactions/presentation/transaction_notifier.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_destinations_section.dart';
import 'favorite_list_cards.dart';
import 'favorite_providers.dart';
import 'favorite_screen_style.dart';

class EwalletFavoritesSection extends ConsumerStatefulWidget {
  const EwalletFavoritesSection({
    super.key,
    required this.providers,
    required this.onSelected,
  });

  final Map<String, String> providers;
  final void Function(String providerCode, String customerNumber) onSelected;

  @override
  ConsumerState<EwalletFavoritesSection> createState() =>
      _EwalletFavoritesSectionState();
}

class _EwalletFavoritesSectionState
    extends ConsumerState<EwalletFavoritesSection> {
  bool _isBusy = false;

  static const _demoFavorites = [
    FavoriteDestination(
      id: 1,
      service: FavoriteService.ewallet,
      providerCode: 'gopay',
      customerNumber: '08561234890',
      label: 'GoPay Customer - NUR D...',
    ),
    FavoriteDestination(
      id: 2,
      service: FavoriteService.ewallet,
      providerCode: 'dana',
      customerNumber: '081289012345',
      label: 'DANA - Budi Santoso',
    ),
  ];

  List<({String providerCode, String number})> _extractHistoryItems(
    List<TransactionEntity> transactions,
    Set<String> favoritedKeys, {
    required int limit,
  }) {
    final results = <({String providerCode, String number})>[];
    final seen = <String>{...favoritedKeys};

    for (final tx in transactions) {
      final service = FavoriteService.fromTransaction(
        categoryCode: tx.productCategoryCode,
        skuCode: tx.skuCode,
        productName: tx.productName,
      );
      if (service != FavoriteService.ewallet) continue;

      final provider = FavoriteService.ewallet.inferProviderCode(
        skuCode: tx.skuCode,
        productName: tx.productName,
      );
      if (provider == null || !widget.providers.containsKey(provider)) {
        continue;
      }

      final cleaned = FavoriteService.ewallet.cleanNumber(tx.customerNumber);
      if (cleaned.isEmpty || !FavoriteService.ewallet.isValidNumber(cleaned)) {
        continue;
      }

      final key = '$provider:$cleaned';
      if (seen.add(key)) {
        results.add((providerCode: provider, number: cleaned));
        if (results.length >= limit) break;
      }
    }

    return results;
  }

  Future<void> _starHistoryItem(
    int? accountId,
    bool isMockup,
    String providerCode,
    String number,
  ) async {
    if (isMockup || accountId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMockup
                ? 'Mode demo aktif — masuk dengan akun asli untuk menyimpan favorit.'
                : 'Silakan login terlebih dahulu untuk menyimpan nomor favorit.',
          ),
        ),
      );
      return;
    }

    if (_isBusy) return;
    setState(() => _isBusy = true);

    final saved = await showFavoriteEditorDialog(
      context,
      service: FavoriteService.ewallet,
      providers: widget.providers,
      initialProvider: providerCode,
      initialNumber: number,
      onSave: (provider, cleanNumber, label) async {
        final currentUserId = ref.read(authNotifierProvider).user?.id;
        if (currentUserId != accountId || ref.read(mockupModeProvider)) {
          throw AppException.unauthorized();
        }
        await ref.read(favoriteRepositoryProvider).save(
              service: FavoriteService.ewallet.code,
              providerCode: provider,
              customerNumber: cleanNumber,
              label: label,
            );
      },
    );

    if (!mounted) return;
    if (saved == true) {
      refreshFavorites(ref, accountId, FavoriteService.ewallet);
    }
    setState(() => _isBusy = false);
  }

  Future<void> _unstarFavorite(
    int? accountId,
    bool isMockup,
    FavoriteDestination favorite,
  ) async {
    if (isMockup || accountId == null || _isBusy) return;
    setState(() => _isBusy = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hapus favorit?'),
          content: Text(
            'Hapus ${favorite.label ?? favorite.customerNumber} dari daftar favorit?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await ref.read(favoriteRepositoryProvider).delete(favorite.id);
      if (!mounted) return;
      refreshFavorites(ref, accountId, FavoriteService.ewallet);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppException ? error.message : 'Favorit gagal dihapus.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMockup = ref.watch(mockupModeProvider);
    final accountId = ref.watch(
      authNotifierProvider.select((auth) => auth.user?.id),
    );
    final canManage = !isMockup && accountId != null;
    final feed = canManage
        ? ref.watch(favoriteFeedProvider((accountId, FavoriteService.ewallet)))
        : null;
    final transactions = ref.watch(
      transactionHistoryProvider.select((history) => history.transactions),
    );

    final favorites = (isMockup
            ? _demoFavorites
            : (feed?.items ?? const <FavoriteDestination>[]))
        .where(
          (fav) =>
              fav.providerCode != null &&
              widget.providers.containsKey(fav.providerCode),
        )
        .toList(growable: false);

    final favoritedKeys = favorites
        .map(
          (fav) =>
              '${fav.providerCode}:${FavoriteService.ewallet.cleanNumber(fav.customerNumber)}',
        )
        .toSet();

    final historyItems = _extractHistoryItems(
      transactions,
      favoritedKeys,
      limit: favorites.isEmpty ? 2 : 1,
    );

    if (canManage &&
        (feed?.isLoading ?? false) &&
        favorites.isEmpty &&
        historyItems.isEmpty) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Daftar Favorit',
                  style: FavoriteScreenStyle.text(18, weight: FontWeight.w600),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: FavoriteLoadingCard()),
          ],
        ),
      );
    }

    if (favorites.isEmpty && historyItems.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final cards = <Widget>[
      for (final item in historyItems)
        FavoriteDestinationCard(
          key: ValueKey('ewallet_hist_${item.providerCode}_${item.number}'),
          favorite: FavoriteDestination(
            id: -item.number.hashCode,
            service: FavoriteService.ewallet,
            providerCode: item.providerCode,
            customerNumber: item.number,
            label: 'Riwayat • ${widget.providers[item.providerCode]}',
          ),
          service: FavoriteService.ewallet,
          providerLabel: widget.providers[item.providerCode],
          onTap: () => widget.onSelected(item.providerCode, item.number),
          trailing: IconButton(
            onPressed: _isBusy
                ? null
                : () => _starHistoryItem(
                      accountId,
                      isMockup,
                      item.providerCode,
                      item.number,
                    ),
            icon: const Icon(Icons.star_outline_rounded, size: 22),
            color: FavoriteScreenStyle.muted,
            tooltip: 'Simpan ke favorit',
          ),
        ),
      for (final favorite in favorites)
        FavoriteDestinationCard(
          key: ValueKey('ewallet_fav_${favorite.id}'),
          favorite: favorite,
          service: FavoriteService.ewallet,
          providerLabel: widget.providers[favorite.providerCode],
          onTap: () => widget.onSelected(
            favorite.providerCode!,
            favorite.customerNumber,
          ),
          trailing: IconButton(
            onPressed: _isBusy
                ? null
                : () => _unstarFavorite(accountId, isMockup, favorite),
            icon: const Icon(Icons.star_rounded, size: 22),
            color: const Color(0xFFF59E0B),
            tooltip: 'Hapus dari favorit',
          ),
        ),
    ];

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                favorites.isEmpty ? 'Terakhir Top Up' : 'Daftar Favorit',
                style: FavoriteScreenStyle.text(
                  18,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => cards[index],
              childCount: cards.length,
            ),
          ),
        ],
      ),
    );
  }
}
