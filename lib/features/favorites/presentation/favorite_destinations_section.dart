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
    final saved = await showFavoriteEditorDialog(
      context,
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

Future<bool?> showFavoriteEditorDialog(
  BuildContext context, {
  required FavoriteService service,
  Map<String, String> providers = const {},
  FavoriteDestination? favorite,
  String? initialProvider,
  String? initialNumber,
  required Future<void> Function(String? provider, String number, String? label)
  onSave,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FavoriteEditor(
      service: service,
      providers: providers,
      favorite: favorite,
      initialProvider: initialProvider,
      initialNumber: initialNumber,
      onSave: onSave,
    ),
  );
}

class _FavoriteEditor extends StatefulWidget {
  const _FavoriteEditor({
    required this.service,
    required this.providers,
    this.favorite,
    this.initialProvider,
    this.initialNumber,
    required this.onSave,
  });

  final FavoriteService service;
  final Map<String, String> providers;
  final FavoriteDestination? favorite;
  final String? initialProvider;
  final String? initialNumber;
  final Future<void> Function(String? provider, String number, String? label)
  onSave;

  @override
  State<_FavoriteEditor> createState() => _FavoriteEditorState();
}

class _FavoriteEditorState extends State<_FavoriteEditor> {
  final _form = GlobalKey<FormState>();
  late String? _provider =
      widget.favorite?.providerCode ?? widget.initialProvider;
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
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF59E0B),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.favorite == null
                                ? 'Tambah Favorit'
                                : 'Ubah Favorit',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            widget.service.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (widget.providers.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _provider,
                    decoration: InputDecoration(
                      labelText: providerLabel,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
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
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  initialValue:
                      widget.favorite?.customerNumber ?? widget.initialNumber,
                  decoration: InputDecoration(
                    labelText: widget.service.numberLabel,
                    prefixIcon: const Icon(Icons.phone_android_rounded, size: 20),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: widget.favorite?.label,
                  autofocus: widget.initialNumber != null,
                  decoration: InputDecoration(
                    labelText: 'Nama favorit (opsional)',
                    hintText: 'Contoh: Ibu, Adik, Kantor',
                    prefixIcon: const Icon(Icons.label_outline_rounded, size: 20),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  maxLength: 80,
                  enabled: !_isSaving,
                  onSaved: (value) => _label = value!.trim(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSaving ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSaving ? null : _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(_isSaving ? 'Menyimpan…' : 'Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
