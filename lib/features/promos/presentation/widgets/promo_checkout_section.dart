import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../domain/promo_entity.dart';
import '../promo_notifier.dart';

class PromoCheckoutSection extends ConsumerWidget {
  final String skuCode;
  final int? amountCents;
  final int? categoryId;
  final PromoValidationResult? appliedPromo;
  final ValueChanged<PromoValidationResult?> onPromoChanged;

  const PromoCheckoutSection({
    super.key,
    required this.skuCode,
    this.amountCents,
    this.categoryId,
    required this.appliedPromo,
    required this.onPromoChanged,
  });

  Future<void> _openPicker(BuildContext context, WidgetRef ref) async {
    final result = await PromoPickerSheet.show(
      context: context,
      skuCode: skuCode,
      amountCents: amountCents,
      categoryId: categoryId,
      initialCode: appliedPromo?.promo.code,
    );
    if (result != null) {
      onPromoChanged(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promo = appliedPromo;

    if (promo != null) {
      final hasDiscount = promo.discount > 0;
      final hasCashback = promo.cashback > 0;
      final benefitText = hasDiscount
          ? 'Hemat ${CurrencyFormatter.clean(promo.discountDisplay)}'
          : hasCashback
              ? 'Cashback ${CurrencyFormatter.clean(promo.cashbackDisplay)}'
              : promo.promo.name;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.accentMint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.accentEmeraldDark.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.accentEmeraldDark.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.local_offer_rounded,
                size: 18,
                color: AppColors.accentEmeraldDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () => _openPicker(context, ref),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentEmeraldDark,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            promo.promo.code,
                            style: AppTypography.labelSmall.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            benefitText,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.accentEmeraldDark,
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      promo.promo.name,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Hapus promo',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                ref.read(promoValidationProvider.notifier).clear();
                onPromoChanged(null);
              },
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: () => _openPicker(context, ref),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryNavy.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.local_offer_outlined,
                size: 18,
                color: AppColors.primaryNavy,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pakai Kode Promo / Cashback',
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pilih dari daftar promo atau ketik kode manual',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class PromoPickerSheet extends ConsumerStatefulWidget {
  final String skuCode;
  final int? amountCents;
  final int? categoryId;
  final String? initialCode;

  const PromoPickerSheet({
    super.key,
    required this.skuCode,
    this.amountCents,
    this.categoryId,
    this.initialCode,
  });

  static Future<PromoValidationResult?> show({
    required BuildContext context,
    required String skuCode,
    int? amountCents,
    int? categoryId,
    String? initialCode,
  }) {
    return showModalBottomSheet<PromoValidationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PromoPickerSheet(
        skuCode: skuCode,
        amountCents: amountCents,
        categoryId: categoryId,
        initialCode: initialCode,
      ),
    );
  }

  @override
  ConsumerState<PromoPickerSheet> createState() => _PromoPickerSheetState();
}

class _PromoPickerSheetState extends ConsumerState<PromoPickerSheet> {
  late final TextEditingController _codeController;
  String? _validatingCode;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: widget.initialCode ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(promoValidationProvider.notifier).clearError();
      }
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _applyCode(String code) async {
    setState(() => _validatingCode = code.trim().toUpperCase());
    final result = await ref.read(promoValidationProvider.notifier).validate(
          promoCode: code,
          skuCode: widget.skuCode,
          amount: widget.amountCents,
        );
    if (!mounted) return;
    setState(() => _validatingCode = null);
    if (result != null) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validationState = ref.watch(promoValidationProvider);
    final filter = PromoFilter(categoryId: widget.categoryId);
    final promosAsync = ref.watch(activePromosProvider(filter));
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: 20 + bottomInset,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Pilih Promo & Cashback',
                    style: AppTypography.titleLarge.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Input Kode Manual
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(40),
                      ],
                      onChanged: (_) {
                        ref.read(promoValidationProvider.notifier).clearError();
                      },
                      decoration: InputDecoration(
                        hintText: 'Masukkan kode promo',
                        prefixIcon: const Icon(
                          Icons.confirmation_number_outlined,
                          size: 20,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.borderLight),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.borderLight),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.primaryNavy),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    width: 108,
                    child: CustomButton(
                      text: 'Terapkan',
                      isLoading: validationState.isValidating &&
                          _validatingCode == _codeController.text.trim().toUpperCase(),
                      backgroundColor: AppColors.primaryNavy,
                      onPressed: validationState.isValidating
                          ? null
                          : () => _applyCode(_codeController.text),
                    ),
                  ),
                ],
              ),

              if (validationState.errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          validationState.errorMessage!,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              Text(
                'Promo Aktif Tersedia',
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              Flexible(
                child: promosAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          PromoErrorMapper.toUserMessage(err),
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () => ref.invalidate(activePromosProvider(filter)),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  ),
                  data: (promos) {
                    if (promos.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'Belum ada promo aktif yang tersedia saat ini.',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: promos.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final promo = promos[index];
                        final isThisLoading = validationState.isValidating &&
                            _validatingCode == promo.code.toUpperCase();
                        return _PromoCard(
                          promo: promo,
                          isLoading: isThisLoading,
                          disabled: validationState.isValidating,
                          onTap: () => _applyCode(promo.code),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  final PromoEntity promo;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onTap;

  const _PromoCard({
    required this.promo,
    required this.isLoading,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCashback = promo.isCashback;
    final badgeBg = isCashback
        ? const Color(0xFFFEF3C7)
        : AppColors.accentMint;
    final badgeFg = isCashback
        ? const Color(0xFFB45309)
        : AppColors.accentEmeraldDark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isCashback ? 'CASHBACK ${promo.valueDisplay}' : 'DISKON ${promo.valueDisplay}',
                  style: AppTypography.labelSmall.copyWith(
                    color: badgeFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  promo.code,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.primaryNavy,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: disabled ? null : onTap,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: AppColors.primaryNavy.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Pakai',
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.primaryNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            promo.name,
            style: AppTypography.titleSmall.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (promo.description != null && promo.description!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              promo.description!,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                'Min. ${CurrencyFormatter.clean(promo.minTransactionDisplay)}',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              if (promo.maxDiscountDisplay != null)
                Text(
                  'Maks. ${CurrencyFormatter.clean(promo.maxDiscountDisplay!)}',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              if (promo.remainingQuota != null)
                Text(
                  'Sisa kuota: ${promo.remainingQuota}',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PromoBreakdownRows extends StatelessWidget {
  final PromoValidationResult promoResult;
  final Widget Function(String label, String value) rowBuilder;

  const PromoBreakdownRows({
    super.key,
    required this.promoResult,
    required this.rowBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (promoResult.discount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Diskon (${promoResult.promo.code})',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.accentEmeraldDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '- ${CurrencyFormatter.clean(promoResult.discountDisplay)}',
                  style: AppTypography.bodyLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentEmeraldDark,
                  ),
                ),
              ],
            ),
          ),
        if (promoResult.cashback > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Estimasi Cashback (${promoResult.promo.code})',
                  style: AppTypography.bodySmall.copyWith(
                    color: const Color(0xFFB45309),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '+ ${CurrencyFormatter.clean(promoResult.cashbackDisplay)}',
                  style: AppTypography.bodyLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
