import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/phone_input_formatter.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../../products/presentation/contact_phone_button.dart';
import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_providers.dart';
import 'favorite_screen_style.dart';

class FavoriteNumberForm extends ConsumerStatefulWidget {
  const FavoriteNumberForm({
    super.key,
    required this.accountId,
    required this.initialService,
    this.favorite,
  });

  final int accountId;
  final FavoriteService initialService;
  final FavoriteDestination? favorite;

  @override
  ConsumerState<FavoriteNumberForm> createState() => _FavoriteNumberFormState();
}

class _FavoriteNumberFormState extends ConsumerState<FavoriteNumberForm> {
  static const _services = [
    (
      label: 'Pulsa & Data',
      icon: Icons.smartphone_outlined,
      options: [FavoriteService.pulsa, FavoriteService.data],
    ),
    (
      label: 'Listrik PLN',
      icon: Icons.bolt_outlined,
      options: [FavoriteService.plnToken, FavoriteService.plnBill],
    ),
    (
      label: 'BPJS',
      icon: Icons.health_and_safety_outlined,
      options: [FavoriteService.bpjs],
    ),
    (
      label: 'PDAM',
      icon: Icons.water_drop_outlined,
      options: [FavoriteService.pdam],
    ),
    (
      label: 'E-Wallet',
      icon: Icons.account_balance_wallet_outlined,
      options: [FavoriteService.ewallet],
    ),
    (
      label: 'Game',
      icon: Icons.sports_esports_outlined,
      options: [FavoriteService.game],
    ),
  ];

  final _form = GlobalKey<FormState>();
  late FavoriteService _service = widget.initialService;
  late String? _provider = widget.favorite?.providerCode;
  late final _number = TextEditingController(
    text: _isPhoneService(widget.initialService) &&
            widget.favorite?.customerNumber != null
        ? IndonesianPhoneDashInputFormatter.formatDisplay(
            widget.favorite!.customerNumber,
          )
        : widget.favorite?.customerNumber,
  );
  late final _alias = TextEditingController(text: widget.favorite?.label);

  static bool _isPhoneService(FavoriteService service) => const [
    FavoriteService.pulsa,
    FavoriteService.data,
    FavoriteService.ewallet,
  ].contains(service);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _alias.dispose();
    super.dispose();
  }

  void _selectService(FavoriteService service) {
    if (service == _service) return;
    setState(() {
      _service = service;
      _provider = null;
      _error = null;
      if (_number.text.isNotEmpty) {
        _number.text = _isPhoneService(service)
            ? IndonesianPhoneDashInputFormatter.formatDisplay(_number.text)
            : service.cleanNumber(_number.text);
      }
    });
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (ref.read(mockupModeProvider) ||
        ref.read(authNotifierProvider).user?.id != widget.accountId) {
      setState(() => _error = AppException.unauthorized().message);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final label = _alias.text.trim();
      await ref
          .read(favoriteRepositoryProvider)
          .save(
            id: widget.favorite?.id,
            service: _service.code,
            providerCode: _provider,
            customerNumber: _service.cleanNumber(_number.text),
            label: label.isEmpty ? null : label,
          );
      if (!mounted) return;
      refreshFavorites(ref, widget.accountId, _service);
      Navigator.pop(context, _service);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is AppException
            ? error.message
            : 'Favorit gagal disimpan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.favorite != null;
    final selectedGroup = _services.firstWhere(
      (group) => group.options.contains(_service),
    );
    final providers = _service.providers;
    final selectedProvider = _provider;
    final providerOptions = {
      ...providers,
      if (selectedProvider != null && !providers.containsKey(selectedProvider))
        selectedProvider: selectedProvider,
    };
    final phoneService = _isPhoneService(_service);
    final numberLabel = switch (_service) {
      FavoriteService.pulsa || FavoriteService.data => 'Nomor HP',
      FavoriteService.plnToken || FavoriteService.plnBill => 'ID Pelanggan PLN',
      FavoriteService.bpjs => 'No. VA BPJS',
      FavoriteService.pdam => 'ID Pelanggan PDAM',
      _ => _service.numberLabel,
    };
    final numberHint = switch (_service) {
      FavoriteService.pulsa ||
      FavoriteService.data ||
      FavoriteService.ewallet => '0812-xxxx-xxxx',
      FavoriteService.plnToken || FavoriteService.plnBill => '5412-xxxx-xxxx',
      FavoriteService.bpjs => '000123456xxxx',
      FavoriteService.pdam => '10023456xx',
      FavoriteService.game => 'User ID dan Zone ID jika diperlukan',
    };

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: FavoriteScreenStyle.background,
        appBar: FavoriteScreenStyle.header(
          editing ? 'Ubah Nomor Favorit' : 'Tambah Nomor Favorit',
          onBack: _saving ? null : () => Navigator.maybePop(context),
        ),
        body: Column(
          children: [
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                  children: [
                    Text(
                      'Jenis Layanan',
                      style: FavoriteScreenStyle.text(
                        18,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final group
                              in editing ? [selectedGroup] : _services)
                            FavoriteFilterChip(
                              label: editing ? _service.label : group.label,
                              icon: group.icon,
                              selected: group == selectedGroup,
                              onTap:
                                  _saving || editing || group == selectedGroup
                                  ? null
                                  : () => _selectService(group.options.first),
                            ),
                        ],
                      ),
                    ),
                    if (!editing && selectedGroup.options.length > 1) ...[
                      const SizedBox(height: 12),
                      _FavoriteDropdown<FavoriteService>(
                        key: ValueKey(selectedGroup.label),
                        value: _service,
                        options: {
                          for (final service in selectedGroup.options)
                            service: service.label,
                        },
                        onChanged: _saving ? null : _selectService,
                      ),
                    ],
                    if (providers.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        _service == FavoriteService.game ? 'Game' : 'E-Wallet',
                        style: FavoriteScreenStyle.text(
                          14,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _FavoriteDropdown<String>(
                        key: ValueKey(_service),
                        value: _provider,
                        options: providerOptions,
                        hint: 'Pilih penyedia',
                        onChanged: _saving
                            ? null
                            : (provider) => _provider = provider,
                        validator: (provider) =>
                            provider == null ? 'Pilih penyedia.' : null,
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      numberLabel,
                      style: FavoriteScreenStyle.text(
                        14,
                        weight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      label: numberLabel,
                      child: TextFormField(
                        controller: _number,
                        enabled: !_saving,
                        style: FavoriteScreenStyle.number(16),
                        keyboardType: _service == FavoriteService.game
                            ? TextInputType.text
                            : TextInputType.phone,
                        inputFormatters: phoneService
                            ? const [
                                IndonesianPhoneDashInputFormatter(
                                  maxDigits: 14,
                                ),
                              ]
                            : null,
                        decoration: FavoriteScreenStyle.input(
                          hint: numberHint,
                          suffix: phoneService && !_saving
                              ? ContactPhoneButton(
                                  iconColor: FavoriteScreenStyle.primary,
                                  onPhoneSelected: (number) => _number.text =
                                      IndonesianPhoneDashInputFormatter
                                          .formatDisplay(number),
                                )
                              : null,
                        ),
                        validator: (value) =>
                            _service.isValidNumber(value ?? '')
                            ? null
                            : 'Masukkan nomor atau ID yang valid.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nama Alias',
                      style: FavoriteScreenStyle.text(
                        14,
                        weight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      label: 'Nama Alias',
                      child: TextFormField(
                        controller: _alias,
                        enabled: !_saving,
                        style: FavoriteScreenStyle.text(16),
                        maxLength: 80,
                        buildCounter:
                            (
                              _, {
                              required currentLength,
                              required isFocused,
                              maxLength,
                            }) => null,
                        decoration: FavoriteScreenStyle.input(
                          hint: 'Contoh: HP Ibu, Rumah, Kos',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final alias in const ['HP Ibu', 'Rumah', 'Kantor'])
                          ActionChip(
                            label: Text(
                              alias,
                              style: FavoriteScreenStyle.text(
                                12,
                                weight: FontWeight.w500,
                                color: FavoriteScreenStyle.muted,
                              ),
                            ),
                            backgroundColor: Colors.white,
                            side: const BorderSide(
                              color: FavoriteScreenStyle.border,
                            ),
                            shape: const StadiumBorder(),
                            onPressed: _saving
                                ? null
                                : () => _alias.text = alias,
                          ),
                      ],
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          _error!,
                          style: FavoriteScreenStyle.text(
                            14,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            FavoriteActionBar(
              label: _saving ? 'Menyimpan…' : 'Simpan Nomor Favorit',
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteDropdown<T extends Object> extends StatelessWidget {
  const _FavoriteDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.validator,
  });

  final T? value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;
  final String? hint;
  final FormFieldValidator<T>? validator;

  @override
  Widget build(BuildContext context) {
    final onSelect = onChanged;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: ButtonTheme.fromButtonThemeData(
          data: ButtonTheme.of(context).copyWith(alignedDropdown: true),
          child: DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            menuMaxHeight: 260,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: Colors.white,
            style: FavoriteScreenStyle.text(16),
            decoration: FavoriteScreenStyle.input(hint: hint),
            items: [
              for (final option in options.entries)
                DropdownMenuItem(
                  value: option.key,
                  child: Text(
                    option.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: onSelect == null
                ? null
                : (item) {
                    if (item != null) onSelect(item);
                  },
            validator: validator,
          ),
        ),
      ),
    );
  }
}
