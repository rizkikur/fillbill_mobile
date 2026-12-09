import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_list_cards.dart';
import 'favorite_providers.dart';
import 'favorite_screen_style.dart';

class FavoriteDestinationsSection extends ConsumerStatefulWidget {
  const FavoriteDestinationsSection({
    super.key,
    required this.service,
    this.providerLabels,
    required this.onSelected,
    this.demoFavorites = const [],
  });

  final FavoriteService service;
  final Map<String, String>? providerLabels;
  final void Function(String providerCode, String customerNumber) onSelected;
  final List<FavoriteDestination> demoFavorites;

  Map<String, String> get providers => providerLabels ?? service.providers;

  @override
  ConsumerState<FavoriteDestinationsSection> createState() =>
      _FavoriteDestinationsSectionState();
}

class _FavoriteDestinationsSectionState
    extends ConsumerState<FavoriteDestinationsSection> {
  bool _isManaging = false;
  bool _isBusy = false;

  bool _canWrite(int accountId) =>
      mounted &&
      ref.read(authNotifierProvider).user?.id == accountId &&
      !ref.read(mockupModeProvider);

  Future<void> _edit(int accountId, [FavoriteDestination? favorite]) async {
    setState(() => _isBusy = true);
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FavoriteEditor(
        service: widget.service,
        providers: widget.providers,
        favorite: favorite,
        onSave: (provider, number, label) async {
          if (!_canWrite(accountId)) throw AppException.unauthorized();
          await ref
              .read(favoriteRepositoryProvider)
              .save(
                id: favorite?.id,
                service: widget.service.code,
                providerCode: provider,
                customerNumber: number,
                label: label,
              );
        },
      ),
    );
    if (!mounted) return;
    if (saved == true && _canWrite(accountId)) {
      refreshFavorites(ref, accountId, widget.service);
    }
    setState(() => _isBusy = false);
  }

  Future<void> _delete(int accountId, FavoriteDestination favorite) async {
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
      if (confirmed != true || !_canWrite(accountId)) return;
      await ref.read(favoriteRepositoryProvider).delete(favorite.id);
      if (_canWrite(accountId)) {
        refreshFavorites(ref, accountId, widget.service);
      }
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
    final account = ref.watch(
      authNotifierProvider.select(
        (auth) => (id: auth.user?.id, status: auth.status),
      ),
    );
    final accountId = account.id;
    final canManage = !isMockup && accountId != null;
    final managing = canManage && _isManaging;
    final feed = canManage
        ? ref.watch(favoriteFeedProvider((accountId, widget.service)))
        : null;
    final favorites = isMockup
        ? widget.demoFavorites
        : feed?.items ?? const <FavoriteDestination>[];
    final restoringSession =
        !isMockup &&
        accountId == null &&
        (account.status == AuthStatus.initial ||
            account.status == AuthStatus.loading);

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Daftar Favorit',
                        style: FavoriteScreenStyle.text(
                          18,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (canManage)
                      TextButton(
                        onPressed: _isBusy
                            ? null
                            : () => setState(() => _isManaging = !managing),
                        child: Text(managing ? 'Selesai' : 'Atur'),
                      ),
                  ],
                ),
                if (managing ||
                    (canManage && feed?.hasMore == false && favorites.isEmpty))
                  TextButton.icon(
                    onPressed: _isBusy ? null : () => _edit(accountId),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Favorit'),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          if (restoringSession)
            const SliverToBoxAdapter(child: FavoriteLoadingCard())
          else
            FavoriteCardsSliver(
              items: favorites,
              feed: feed,
              onLoadNext: canManage
                  ? ref
                        .read(
                          favoriteFeedProvider((
                            accountId,
                            widget.service,
                          )).notifier,
                        )
                        .loadNextPage
                  : null,
              emptyDescription: canManage
                  ? 'Simpan tujuan top up lewat tombol Tambah Favorit.'
                  : null,
              itemBuilder: (favorite) {
                final provider = favorite.providerCode;
                final wallet = widget.providers[provider];
                return FavoriteDestinationCard(
                  key: ValueKey(favorite.id),
                  favorite: favorite,
                  service: widget.service,
                  providerLabel: wallet,
                  onTap: managing || wallet == null || provider == null
                      ? null
                      : () => widget.onSelected(
                          provider,
                          favorite.customerNumber,
                        ),
                  trailing: managing
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: _isBusy
                                  ? null
                                  : () => _edit(accountId, favorite),
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              color: FavoriteScreenStyle.muted,
                              tooltip: 'Ubah favorit',
                            ),
                            IconButton(
                              onPressed: _isBusy
                                  ? null
                                  : () => _delete(accountId, favorite),
                              icon: const Icon(Icons.delete_outline, size: 20),
                              color: FavoriteScreenStyle.muted,
                              tooltip: 'Hapus favorit',
                            ),
                          ],
                        )
                      : null,
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FavoriteEditor extends StatefulWidget {
  const _FavoriteEditor({
    required this.service,
    required this.providers,
    this.favorite,
    required this.onSave,
  });

  final FavoriteService service;
  final Map<String, String> providers;
  final FavoriteDestination? favorite;
  final Future<void> Function(String? provider, String number, String? label)
  onSave;

  @override
  State<_FavoriteEditor> createState() => _FavoriteEditorState();
}

class _FavoriteEditorState extends State<_FavoriteEditor> {
  final _form = GlobalKey<FormState>();
  late String? _provider = widget.favorite?.providerCode;
  late String _number;
  late String _label;
  String? _error;
  bool _isSaving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.onSave(_provider, _number, _label.isEmpty ? null : _label);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = error is AppException
            ? error.message
            : 'Favorit gagal disimpan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedProvider = widget.favorite?.providerCode;
    final providerOptions = {
      ...widget.providers,
      if (savedProvider != null && !widget.providers.containsKey(savedProvider))
        savedProvider: savedProvider,
    };
    final providerLabel = widget.service == FavoriteService.game
        ? 'Game'
        : 'E-wallet';
    return PopScope(
      canPop: !_isSaving,
      child: AlertDialog(
        title: Text(
          widget.favorite == null ? 'Tambah Favorit' : 'Ubah Favorit',
        ),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.providers.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _provider,
                  decoration: InputDecoration(labelText: providerLabel),
                  items: providerOptions.entries
                      .map(
                        (provider) => DropdownMenuItem(
                          value: provider.key,
                          child: Text(provider.value),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (provider) => _provider = provider,
                  validator: (provider) =>
                      provider == null ? 'Pilih $providerLabel.' : null,
                ),
              TextFormField(
                initialValue: widget.favorite?.customerNumber,
                decoration: InputDecoration(
                  labelText: widget.service.numberLabel,
                  helperText: widget.service == FavoriteService.game
                      ? 'Gabungkan User ID dan Zone ID bila diperlukan.'
                      : null,
                  helperMaxLines: 2,
                ),
                keyboardType: widget.service == FavoriteService.game
                    ? TextInputType.text
                    : TextInputType.phone,
                enabled: !_isSaving,
                validator: (value) => widget.service.isValidNumber(value ?? '')
                    ? null
                    : 'Masukkan nomor atau ID yang valid.',
                onSaved: (value) =>
                    _number = widget.service.cleanNumber(value!),
              ),
              TextFormField(
                initialValue: widget.favorite?.label,
                decoration: const InputDecoration(
                  labelText: 'Nama favorit (opsional)',
                ),
                maxLength: 80,
                enabled: !_isSaving,
                onSaved: (value) => _label = value!.trim(),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? 'Menyimpan…' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}
