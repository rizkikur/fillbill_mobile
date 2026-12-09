import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_list_cards.dart';
import 'favorite_number_form.dart';
import 'favorite_providers.dart';
import 'favorite_screen_style.dart';

enum _Category {
  all('Semua', []),
  mobile('Pulsa', [FavoriteService.pulsa, FavoriteService.data]),
  electricity('Listrik PLN', [
    FavoriteService.plnToken,
    FavoriteService.plnBill,
  ]),
  bills('BPJS & PDAM', [FavoriteService.bpjs, FavoriteService.pdam]),
  ewallet('E-Wallet', [FavoriteService.ewallet]),
  games('Game', [FavoriteService.game]);

  const _Category(this.label, this.services);

  final String label;
  final List<FavoriteService> services;
}

class FavoriteNumbersScreen extends ConsumerStatefulWidget {
  const FavoriteNumbersScreen({super.key});

  @override
  ConsumerState<FavoriteNumbersScreen> createState() =>
      _FavoriteNumbersScreenState();
}

class _FavoriteNumbersScreenState extends ConsumerState<FavoriteNumbersScreen> {
  static final _numberSeparators = RegExp(r'[\s().-]');

  _Category _category = _Category.all;
  String _query = '';
  bool _isDeleting = false;

  bool get _filtering => _category != _Category.all || _query.isNotEmpty;

  void _loadRemainingForFilter(int accountId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_filtering ||
          ref.read(mockupModeProvider) ||
          ref.read(authNotifierProvider).user?.id != accountId) {
        return;
      }
      final state = ref.read(favoriteFeedProvider((accountId, null)));
      if (state.hasMore && !state.isLoading && !state.hasError) {
        ref
            .read(favoriteFeedProvider((accountId, null)).notifier)
            .loadNextPage();
      }
    });
  }

  Future<void> _openForm(int accountId, {FavoriteDestination? favorite}) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final saved = await Navigator.of(context).push<FavoriteService>(
      MaterialPageRoute(
        builder: (_) => FavoriteNumberForm(
          accountId: accountId,
          initialService:
              favorite?.service ??
              _category.services.firstOrNull ??
              FavoriteService.pulsa,
          favorite: favorite,
        ),
      ),
    );
    if (saved == null || !mounted) return;
    if (_category != _Category.all && !_category.services.contains(saved)) {
      setState(() => _category = _Category.all);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nomor favorit berhasil disimpan.')),
    );
  }

  Future<void> _delete(int accountId, FavoriteDestination favorite) async {
    if (_isDeleting) return;
    setState(() => _isDeleting = true);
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
      if (confirmed != true ||
          !mounted ||
          ref.read(mockupModeProvider) ||
          ref.read(authNotifierProvider).user?.id != accountId) {
        return;
      }
      await ref.read(favoriteRepositoryProvider).delete(favorite.id);
      if (mounted) refreshFavorites(ref, accountId, favorite.service);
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
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  bool _matches(FavoriteDestination favorite) {
    if (_category != _Category.all &&
        !_category.services.contains(favorite.service)) {
      return false;
    }
    final label = favorite.label?.toLowerCase() ?? '';
    final number = favorite.customerNumber.toLowerCase();
    final numberQuery = _query.replaceAll(_numberSeparators, '');
    return label.contains(_query) ||
        number.contains(_query) ||
        (numberQuery.isNotEmpty &&
            number.replaceAll(_numberSeparators, '').contains(numberQuery));
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(mockupModeProvider);
    final accountId = ref.watch(
      authNotifierProvider.select((state) => state.user?.id),
    );
    final canManage = !demo && accountId != null;
    final feed = canManage
        ? ref.watch(favoriteFeedProvider((accountId, null)))
        : null;
    final favorites = feed?.items.where(_matches).toList() ?? [];
    final count = _filtering
        ? (feed?.hasMore == false ? favorites.length : null)
        : feed?.total;
    if (canManage &&
        _filtering &&
        feed!.hasMore &&
        !feed.isLoading &&
        !feed.hasError) {
      _loadRemainingForFilter(accountId);
    }

    return Scaffold(
      backgroundColor: FavoriteScreenStyle.background,
      appBar: FavoriteScreenStyle.header(
        'Nomor Favorit',
        onBack: () => Navigator.maybePop(context),
      ),
      bottomNavigationBar: canManage
          ? FavoriteActionBar(
              label: 'Tambah Nomor Favorit',
              icon: Icons.add,
              onPressed: _isDeleting ? null : () => _openForm(accountId),
            )
          : null,
      body: canManage
          ? CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          onChanged: (text) => setState(
                            () => _query = text.trim().toLowerCase(),
                          ),
                          textInputAction: TextInputAction.search,
                          style: FavoriteScreenStyle.text(16),
                          decoration: FavoriteScreenStyle.input(
                            hint: 'Cari nama atau nomor...',
                            prefix: const Icon(
                              Icons.search,
                              size: 20,
                              color: FavoriteScreenStyle.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: 8,
                            children: [
                              for (final category in _Category.values)
                                FavoriteFilterChip(
                                  label: category.label,
                                  selected: category == _category,
                                  onTap: () =>
                                      setState(() => _category = category),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Daftar Tersimpan',
                                style: FavoriteScreenStyle.text(
                                  18,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (count != null)
                              Text(
                                '$count nomor',
                                style: FavoriteScreenStyle.text(
                                  14,
                                  color: FavoriteScreenStyle.muted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: FavoriteCardsSliver(
                    items: favorites,
                    feed: feed,
                    onLoadNext: ref
                        .read(favoriteFeedProvider((accountId, null)).notifier)
                        .loadNextPage,
                    emptyTitle: _query.isEmpty
                        ? 'Belum ada nomor favorit.'
                        : 'Nomor favorit tidak ditemukan.',
                    emptyDescription: _query.isEmpty
                        ? 'Simpan nomor tujuan lewat tombol Tambah Nomor Favorit.'
                        : 'Coba nama lain atau periksa nomor yang diketik.',
                    itemBuilder: (favorite) => FavoriteDestinationCard(
                      key: ValueKey(favorite.id),
                      favorite: favorite,
                      onTap: _isDeleting || favorite.service == null
                          ? null
                          : () => _openForm(accountId, favorite: favorite),
                      trailing: IconButton(
                        onPressed: _isDeleting
                            ? null
                            : () => _delete(accountId, favorite),
                        tooltip:
                            'Hapus ${favorite.label ?? favorite.service?.label ?? 'Favorit'}',
                        color: FavoriteScreenStyle.muted,
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                demo
                    ? 'Nonaktifkan Mode Mockup di Profil untuk mengelola favorit akun.'
                    : 'Masuk ke akun untuk mengelola nomor favorit.',
              ),
            ),
    );
  }
}
