import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../../transactions/domain/transaction_entity.dart';
import '../../transactions/presentation/transaction_notifier.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_destinations_section.dart';
import 'favorite_providers.dart';

/// Horizontal quick chips shown below the phone input on Pulsa & Paket Data:
/// 1. No favorites and no history -> renders nothing (`SizedBox.shrink()`).
/// 2. No favorites, has history -> up to 2 recent history chips with outline star.
/// 3. Has favorites -> 1 latest non-favorited history chip (outline star) +
///    favorite chips (glowing yellow star).
class QuickFavoriteChipsRow extends ConsumerStatefulWidget {
  const QuickFavoriteChipsRow({
    super.key,
    required this.service,
    required this.currentNumber,
    required this.onSelected,
  });

  final FavoriteService service;
  final String currentNumber;
  final ValueChanged<String> onSelected;

  @override
  ConsumerState<QuickFavoriteChipsRow> createState() =>
      _QuickFavoriteChipsRowState();
}

class _QuickFavoriteChipsRowState extends ConsumerState<QuickFavoriteChipsRow> {
  bool _isBusy = false;

  static const _demoPulsaFavorites = [
    FavoriteDestination(
      id: -1,
      service: FavoriteService.pulsa,
      customerNumber: '081234567890',
      label: 'Ibu',
    ),
    FavoriteDestination(
      id: -2,
      service: FavoriteService.pulsa,
      customerNumber: '085788123401',
      label: 'Pribadi',
    ),
  ];

  static const _demoDataFavorites = [
    FavoriteDestination(
      id: -11,
      service: FavoriteService.data,
      customerNumber: '085788123401',
      label: 'Pribadi',
    ),
    FavoriteDestination(
      id: -12,
      service: FavoriteService.data,
      customerNumber: '081234567890',
      label: 'Modem Rumah',
    ),
  ];

  bool _matchesService(TransactionEntity tx) {
    final category = tx.productCategoryCode?.toLowerCase();
    if (category != null && category.isNotEmpty) {
      return category == widget.service.code;
    }

    final lowerName = tx.productName.toLowerCase();
    final lowerSku = tx.skuCode.toLowerCase();
    final isData = lowerName.contains('data') ||
        lowerName.contains('gb') ||
        lowerName.contains('kuota') ||
        lowerSku.contains('data') ||
        lowerSku.contains('gb');
    final isOtherService = tx.isPlnToken ||
        lowerName.contains('pln') ||
        lowerName.contains('pdam') ||
        lowerName.contains('bpjs') ||
        lowerName.contains('game') ||
        lowerName.contains('gopay') ||
        lowerName.contains('ovo') ||
        lowerName.contains('dana') ||
        lowerName.contains('shopeepay');

    if (isOtherService) return false;
    return widget.service == FavoriteService.data ? isData : !isData;
  }

  List<String> _extractHistoryNumbers(
    List<TransactionEntity> transactions,
    Set<String> favoritedNumbers, {
    required int limit,
  }) {
    final results = <String>[];
    final seen = <String>{...favoritedNumbers};

    for (final tx in transactions) {
      if (!_matchesService(tx)) continue;
      final cleaned = widget.service.cleanNumber(tx.customerNumber);
      if (cleaned.isEmpty || !widget.service.isValidNumber(cleaned)) continue;
      if (seen.add(cleaned)) {
        results.add(cleaned);
        if (results.length >= limit) break;
      }
    }

    return results;
  }

  Future<void> _starHistoryNumber(
    int? accountId,
    bool isMockup,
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
      service: widget.service,
      providers: widget.service.providers,
      initialNumber: number,
      onSave: (provider, cleanNumber, label) async {
        final currentUserId = ref.read(authNotifierProvider).user?.id;
        if (currentUserId != accountId || ref.read(mockupModeProvider)) {
          throw AppException.unauthorized();
        }
        await ref.read(favoriteRepositoryProvider).save(
              service: widget.service.code,
              providerCode: provider,
              customerNumber: cleanNumber,
              label: label,
            );
      },
    );

    if (!mounted) return;
    if (saved == true) {
      refreshFavorites(ref, accountId, widget.service);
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
      refreshFavorites(ref, accountId, widget.service);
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
        ? ref.watch(favoriteFeedProvider((accountId, widget.service)))
        : null;
    final transactions = ref.watch(
      transactionHistoryProvider.select((history) => history.transactions),
    );

    final favorites = isMockup
        ? (widget.service == FavoriteService.data
            ? _demoDataFavorites
            : _demoPulsaFavorites)
        : (feed?.items ?? const <FavoriteDestination>[]);

    final favoritedNumbers = favorites
        .map((fav) => widget.service.cleanNumber(fav.customerNumber))
        .where((num) => num.isNotEmpty)
        .toSet();

    final historyNumbers = _extractHistoryNumbers(
      transactions,
      favoritedNumbers,
      limit: favorites.isEmpty ? 2 : 1,
    );

    if (favorites.isEmpty && historyNumbers.isEmpty) {
      return const SizedBox.shrink();
    }

    final normalizedCurrent = widget.service.cleanNumber(widget.currentNumber);
    final chips = <_QuickChipItem>[
      for (final number in historyNumbers)
        _QuickChipItem(
          key: ValueKey('quick_hist_${widget.service.code}_$number'),
          initial: 'R',
          title: 'Riwayat',
          number: number,
          isFavorite: false,
          isSelected: normalizedCurrent.isNotEmpty && number == normalizedCurrent,
          onTap: () => widget.onSelected(number),
          onStarTap: () => _starHistoryNumber(accountId, isMockup, number),
        ),
      for (final fav in favorites)
        () {
          final title = (fav.label != null && fav.label!.trim().isNotEmpty)
              ? fav.label!.trim()
              : fav.customerNumber;
          final initial = title.isNotEmpty ? title[0].toUpperCase() : '#';
          final cleanedFav = widget.service.cleanNumber(fav.customerNumber);
          return _QuickChipItem(
            key: ValueKey('quick_fav_${widget.service.code}_${fav.id}'),
            initial: initial,
            title: title,
            number: fav.customerNumber,
            isFavorite: true,
            isSelected:
                normalizedCurrent.isNotEmpty && cleanedFav == normalizedCurrent,
            onTap: () => widget.onSelected(fav.customerNumber),
            onStarTap: () => _unstarFavorite(accountId, isMockup, fav),
          );
        }(),
    ];

    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) => chips[index],
      ),
    );
  }
}

class _QuickChipItem extends StatelessWidget {
  const _QuickChipItem({
    super.key,
    required this.initial,
    required this.title,
    required this.number,
    required this.isFavorite,
    required this.isSelected,
    required this.onTap,
    required this.onStarTap,
  });

  final String initial;
  final String title;
  final String number;
  final bool isFavorite;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onStarTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.accentEmerald.withValues(alpha: 0.08)
          : AppColors.surfaceWhite,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, maxWidth: 230),
          padding: const EdgeInsets.only(left: 10, right: 4, top: 6, bottom: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? AppColors.accentEmeraldDark
                  : AppColors.borderLight,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isFavorite
                      ? const Color(0xFFFEF3C7)
                      : AppColors.accentEmerald.withValues(alpha: 0.14),
                ),
                child: Text(
                  initial,
                  style: AppTypography.labelMedium.copyWith(
                    color: isFavorite
                        ? const Color(0xFFB45309)
                        : AppColors.accentEmeraldDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMedium.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      number,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                onPressed: onStarTap,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                tooltip: isFavorite ? 'Hapus dari favorit' : 'Simpan ke favorit',
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 20,
                  color: isFavorite
                      ? const Color(0xFFF59E0B)
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
