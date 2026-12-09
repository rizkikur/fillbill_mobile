import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/phone_input_formatter.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../../../core/widgets/dashed_divider.dart';
import '../../favorites/presentation/ewallet_favorites_section.dart';
import '../../promos/domain/promo_entity.dart';
import '../../promos/presentation/widgets/promo_checkout_section.dart';
import '../../transactions/domain/transaction_entity.dart';
import '../../transactions/presentation/pin_dialog.dart';
import '../../transactions/presentation/receipt_screen.dart';
import '../domain/product_entity.dart';
import 'contact_phone_button.dart';
import 'product_notifier.dart';

class EmoneyTransactionScreen extends ConsumerStatefulWidget {
  const EmoneyTransactionScreen({super.key});

  @override
  ConsumerState<EmoneyTransactionScreen> createState() => _EmoneyTransactionScreenState();
}

class _EmoneyTransactionScreenState extends ConsumerState<EmoneyTransactionScreen> {
  // Step navigation: 0 = Hub/Daftar Top-up ala Livin', 1 = Input Nomor, 2 = Nominal & Pilihan
  int _currentStep = 0;

  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _nominalController = TextEditingController();

  final List<Map<String, dynamic>> _wallets = [
    {'name': 'ShopeePay', 'code': 'SPAY', 'providerCode': 'shopeepay', 'color': Color(0xFFEE4D2D), 'brandTag': 'S Pay'},
    {'name': 'LinkAja!', 'code': 'LINKAJA', 'providerCode': 'linkaja', 'color': Color(0xFFED1C24), 'brandTag': 'LinkAja!'},
    {'name': 'DANA', 'code': 'DNAP', 'providerCode': 'dana', 'color': Color(0xFF118EEA), 'brandTag': 'DANA'},
    {'name': 'GoPay', 'code': 'GOPAY', 'providerCode': 'gopay', 'color': Color(0xFF00AED6), 'brandTag': 'gopay'},
    {'name': 'OVO', 'code': 'OVO', 'providerCode': 'ovo', 'color': Color(0xFF4C3494), 'brandTag': 'OVO'},
  ];

  late Map<String, dynamic> _selectedWallet;
  String _verifiedCustomerName = '';
  int? _verifiedInquiryId;
  DateTime? _verifiedInquiryExpiry;
  int? _verifiedInquiryFee;
  String? _verifiedInquirySku;
  bool _isInquiring = false;

  List<Map<String, dynamic>> _denoms = [];
  ProductEntity? _openProduct;
  List<ProductEntity>? _cachedEmoneyProducts;
  int _checkoutRevision = 0;

  Map<String, dynamic>? _selectedDenom;
  int _activeRequestId = 0;
  bool _isLoadingProducts = false;

  final NumberFormat _thousandFormatter = NumberFormat('#,###', 'id_ID');

  String get _cleanPhone =>
      IndonesianPhoneDashInputFormatter.normalizeDigits(_phoneController.text);

  void _setFormattedPhone(String raw) {
    _phoneController.text = IndonesianPhoneDashInputFormatter.formatDisplay(raw);
  }

  void _resetPhoneInput() {
    if (ref.read(mockupModeProvider)) {
      _setFormattedPhone('081380312000');
    } else {
      _phoneController.clear();
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedWallet = _wallets[2]; // Default DANA
    _resetPhoneInput();
  }

  int get _parsedNominal {
    final rawDigits = _nominalController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(rawDigits) ?? 0;
  }

  ProductEntity? get _checkoutProduct =>
      (_selectedDenom?['product'] as ProductEntity?) ?? _openProduct;

  bool get _isNominalValid {
    final product = _checkoutProduct;
    final amount = _parsedNominal * 100;
    if (product == null || amount <= 0) return false;
    if (!product.isOpenAmount) return amount == product.baseAmountCents;
    final min = product.minAmountCents;
    final max = product.maxAmountCents;
    return min != null && max != null && amount >= min && amount <= max;
  }

  void _invalidateCheckout() {
    _checkoutRevision++;
    _verifiedCustomerName = '';
    _verifiedInquiryId = null;
    _verifiedInquiryExpiry = null;
    _verifiedInquiryFee = null;
    _verifiedInquirySku = null;
    _isInquiring = false;
  }

  String? get _nominalErrorText {
    final nominal = _parsedNominal;
    if (nominal <= 0) return null;
    final amountCents = nominal * 100;
    final product = _checkoutProduct;
    if (product != null) {
      if (product.isOpenAmount) {
        final min = product.minAmountCents ?? 0;
        final max = product.maxAmountCents ?? 0;
        if (amountCents < min) {
          return 'Minimal top up ${CurrencyFormatter.formatCents(min)}';
        }
        if (max > 0 && amountCents > max) {
          return 'Maksimal top up ${CurrencyFormatter.formatCents(max)}';
        }
        return null;
      }
      if (amountCents != product.baseAmountCents) {
        return 'Pilih nominal yang tersedia';
      }
      return null;
    }
    if (_openProduct == null && _denoms.isNotEmpty) {
      return 'Pilih nominal yang tersedia';
    }
    return null;
  }

  void _onNominalChanged(String text) {
    final rawDigits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (rawDigits.isEmpty) {
      setState(() {
        _selectedDenom = null;
      });
      return;
    }

    final val = int.tryParse(rawDigits) ?? 0;
    final formatted = _thousandFormatter.format(val);

    if (_nominalController.text != formatted) {
      _nominalController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    Map<String, dynamic>? match;
    for (final d in _denoms) {
      if ((d['amount'] as int?) == val) {
        match = d;
        break;
      }
    }

    setState(() {
      _selectedDenom = match;
    });
  }

  void _selectPresetDenom(Map<String, dynamic> denom) {
    final amount = denom['amount'] as int;
    final formatted = _thousandFormatter.format(amount);
    setState(() {
      _selectedDenom = denom;
      _nominalController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    });
  }

  Future<void> _loadLiveEmoneyProducts({bool forceRefresh = false}) async {
    final request = ++_activeRequestId;
    final brand = _selectedWallet['providerCode'] as String;
    final demo = ref.read(mockupModeProvider);
    setState(() {
      _invalidateCheckout();
      _isLoadingProducts = true;
      _openProduct = null;
      _denoms = [];
      _selectedDenom = null;
      _nominalController.clear();
    });

    final List<ProductEntity> allProducts;
    if (demo) {
      allProducts = [
        ProductEntity.fromJson({
          'sku_code': "${_selectedWallet['code']}OPEN",
          'name': _selectedWallet['name'],
          'open_amount': true,
          'min_amount': 1000000,
          'max_amount': 1000000000,
          'admin_fee': 100000,
        }),
      ];
    } else if (!forceRefresh && _cachedEmoneyProducts != null) {
      allProducts = _cachedEmoneyProducts!;
    } else {
      final fetched = await ref.read(productRepositoryProvider).getProducts(
        category: 'emoney',
        type: 'prepaid',
      );
      if (fetched.isNotEmpty) {
        _cachedEmoneyProducts = fetched;
      }
      allProducts = fetched;
    }

    final products = demo
        ? allProducts
        : allProducts.where((p) {
            final operator = p.operatorCode?.trim().toLowerCase();
            final wallet = switch (operator) {
              'dnap' => 'dana',
              'gpc' => 'gopay',
              'spay' => 'shopeepay',
              null || '' => p.providerCode?.trim().toLowerCase(),
              _ => operator,
            };
            return p.isActive && wallet == brand;
          }).toList();

    if (!mounted || request != _activeRequestId) return;
    final openProducts = products.where((p) =>
        p.isOpenAmount &&
        (p.minAmountCents ?? 0) > 0 &&
        (p.maxAmountCents ?? 0) >= p.minAmountCents! &&
        p.adminFeeCents >= 0).toList();
    final open = openProducts.length == 1 ? openProducts.single : null;
    final fixed = products.where((p) =>
        !p.isOpenAmount &&
        (p.baseAmountCents ?? 0) > 0 &&
        p.baseAmountCents! % 100 == 0 &&
        p.sellPriceCents >= p.baseAmountCents!).toList();

    setState(() {
      _isLoadingProducts = false;
      _openProduct = open;
      _denoms = [
        ...fixed.map((p) => {
          'product': p,
          'sku': p.skuCode,
          'amount': p.baseAmountCents! ~/ 100,
        }),
        if (fixed.isEmpty && open != null)
          for (final amount in [20000, 50000, 100000, 200000, 300000, 500000])
            if (amount * 100 >= (open.minAmountCents ?? 0) &&
                amount * 100 <= (open.maxAmountCents ?? 0))
              {'product': open, 'sku': open.skuCode, 'amount': amount},
      ];
    });
  }

  ProductEntity? get _inquiryProductForPhone =>
      _openProduct ?? (_denoms.isNotEmpty ? _denoms.first['product'] as ProductEntity? : null);

  Future<bool> _performPhoneInquiry(ProductEntity product, String phone, int revision) async {
    final demo = ref.read(mockupModeProvider);
    if (demo && phone == '081380312001') {
      throw const AppException(message: 'Nomor akun demo tidak terdaftar.');
    }
    final data = demo
        ? {
            'id': 999,
            'customer_name': 'Pelanggan Demo',
            'customer_number': phone,
            'status': 'success',
            'admin_fee': product.adminFeeCents,
          }
        : await ref.read(productRepositoryProvider).inquireProduct(
            skuCode: product.skuCode,
            customerNumber: phone,
          );
    if (!mounted || revision != _checkoutRevision) return false;
    final name = data['customer_name']?.toString().trim() ?? '';
    final id = data['id'];
    final expiry = DateTime.tryParse(data['expires_at']?.toString() ?? '');
    final inquiryProduct = data['product'];
    final quotedFee = data['admin_fee'];
    if (id is! int ||
        id <= 0 ||
        name.isEmpty ||
        data['customer_number'] != phone ||
        data['status'] != 'success' ||
        (inquiryProduct is Map && inquiryProduct['sku_code'] != product.skuCode) ||
        (product.isOpenAmount && (quotedFee is! int || quotedFee < 0)) ||
        (!demo && expiry == null)) {
      throw const AppException(message: 'Hasil pengecekan akun tidak valid. Coba lagi.');
    }
    setState(() {
      _verifiedCustomerName = name;
      _verifiedInquiryId = id;
      _verifiedInquiryExpiry = expiry;
      _verifiedInquiryFee = quotedFee is int ? quotedFee : product.adminFeeCents;
      _verifiedInquirySku = product.skuCode;
    });
    return true;
  }

  Future<void> _continueToNominal() async {
    final phone = _cleanPhone;
    if (phone.length < 10 || _isInquiring) return;
    final product = _inquiryProductForPhone;
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk e-wallet sedang dimuat atau belum tersedia.')),
      );
      return;
    }

    final revision = ++_checkoutRevision;
    setState(() {
      _verifiedCustomerName = '';
      _verifiedInquiryId = null;
      _verifiedInquiryExpiry = null;
      _verifiedInquiryFee = null;
      _verifiedInquirySku = null;
      _isInquiring = true;
    });

    try {
      final ok = await _performPhoneInquiry(product, phone, revision);
      if (!ok || !mounted || revision != _checkoutRevision) return;
      setState(() => _currentStep = 2);
    } catch (error) {
      if (!mounted || revision != _checkoutRevision) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppException ? error.message : 'Nomor akun belum dapat diperiksa.',
          ),
        ),
      );
    } finally {
      if (mounted && revision == _checkoutRevision) {
        setState(() => _isInquiring = false);
      }
    }
  }

  Future<void> _verifyAndConfirm() async {
    final product = _checkoutProduct;
    if (product == null || !_isNominalValid || _isInquiring) return;
    final phone = _cleanPhone;
    final amount = _parsedNominal * 100;
    final demo = ref.read(mockupModeProvider);
    final hasFreshInquiry = _verifiedInquiryId != null &&
        _verifiedInquirySku == product.skuCode &&
        (demo ||
            (_verifiedInquiryExpiry != null &&
                _verifiedInquiryExpiry!.isAfter(DateTime.now())));

    if (hasFreshInquiry) {
      final total = product.isOpenAmount
          ? amount + (_verifiedInquiryFee ?? product.adminFeeCents)
          : product.sellPriceCents;
      _showMandiriConfirmationSheet(
        product,
        phone,
        amount,
        total,
        _verifiedInquiryId!,
        _verifiedInquiryExpiry,
        _checkoutRevision,
      );
      return;
    }

    final revision = ++_checkoutRevision;
    setState(() => _isInquiring = true);
    try {
      final ok = await _performPhoneInquiry(product, phone, revision);
      if (!ok || !mounted || revision != _checkoutRevision) return;
      final total = product.isOpenAmount
          ? amount + (_verifiedInquiryFee ?? product.adminFeeCents)
          : product.sellPriceCents;
      _showMandiriConfirmationSheet(
        product,
        phone,
        amount,
        total,
        _verifiedInquiryId!,
        _verifiedInquiryExpiry,
        revision,
      );
    } catch (error) {
      if (!mounted || revision != _checkoutRevision) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is AppException ? error.message : 'Nomor akun belum dapat diperiksa.'),
      ));
    } finally {
      if (mounted && revision == _checkoutRevision) setState(() => _isInquiring = false);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _nominalController.dispose();
    super.dispose();
  }

  // Slide-up Bottom Sheet Konfirmasi Top-up Ala Livin' Mandiri
  void _showMandiriConfirmationSheet(
    ProductEntity product, String phone, int amount, int total,
    int inquiryId, DateTime? expiry, int revision,
  ) {
    final pageContext = context;
    final nominalDisplay = CurrencyFormatter.formatCents(amount);
    final feeDisplay = CurrencyFormatter.formatCents(total - amount);
    final totalDisplay = CurrencyFormatter.formatCents(total);
    var confirmed = false;

    bool canPay() {
      if (!pageContext.mounted || revision != _checkoutRevision) return false;
      if (expiry == null || expiry.isAfter(DateTime.now())) return true;
      setState(_invalidateCheckout);
      ScaffoldMessenger.of(pageContext).showSnackBar(
        const SnackBar(content: Text('Inquiry sudah kedaluwarsa. Silakan cek ulang.')),
      );
      return false;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        bool isExpanded = true;
        PromoValidationResult? appliedPromo;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            final effectiveTotalCents = appliedPromo?.finalPay ?? total;
            final effectiveTotalDisplay = appliedPromo != null
                ? CurrencyFormatter.clean(appliedPromo!.finalPayDisplay)
                : totalDisplay;
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header Konfirmasi Top-up
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Konfirmasi Top-up',
                          style: AppTypography.displayMedium.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 22),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  const SizedBox(height: 16),

                  // Identitas E-Wallet Box (Logo + Nama + Nomor)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          _buildBrandAvatarCircle(_selectedWallet['code'] as String, size: 46),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedWallet['name'] as String,
                                  style: AppTypography.titleMedium.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  phone,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Accordion Rincian Transaksi (Bisa Buka-Tutup ▾)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: InkWell(
                      onTap: () {
                        setSheetState(() {
                          isExpanded = !isExpanded;
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Rincian Transaksi',
                              style: AppTypography.titleSmall.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                            Icon(
                              isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (isExpanded) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          const SizedBox(height: 4),
                          _buildSheetRow('ID Pelanggan', phone),
                          _buildSheetRow('Nama Pelanggan', _verifiedCustomerName),
                          _buildSheetRow('Nominal Top Up', nominalDisplay),
                          _buildSheetRow('Biaya Transaksi', feeDisplay),
                          if (appliedPromo != null)
                            PromoBreakdownRows(
                              promoResult: appliedPromo!,
                              rowBuilder: _buildSheetRow,
                            ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: PromoCheckoutSection(
                      skuCode: product.skuCode,
                      amountCents: product.isOpenAmount ? amount : product.sellPriceCents,
                      appliedPromo: appliedPromo,
                      onPromoChanged: (res) =>
                          setSheetState(() => appliedPromo = res),
                    ),
                  ),

                  const SizedBox(height: 14),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: DashedDivider(color: Color(0xFFCBD5E1), dashWidth: 5, dashSpace: 4),
                  ),
                  const SizedBox(height: 14),

                  // Nominal Total Pembayaran
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Total Pembayaran',
                          style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w600, fontSize: 14.5),
                        ),
                        Text(
                          effectiveTotalDisplay,
                          style: AppTypography.displayMedium.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentEmeraldDark,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Tombol Geser untuk Bayar (Slide to Confirm) - Jarak Aman Bawah (bottom: 36px)
                  Padding(
                    padding: const EdgeInsets.only(top: 22, bottom: 36, left: 20, right: 20),
                    child: SlideToPayButton(
                      labelText: 'Geser untuk Top Up',
                      onCompleted: () async {
                        if (confirmed) return;
                        confirmed = true;
                        Navigator.of(sheetContext).pop();
                        if (!canPay()) return;
                        final pin = await PinDialog.show(pageContext);
                        if (!pageContext.mounted || !canPay() || pin?.length != 6) return;

                        final tempTx = TransactionEntity(
                          id: 0,
                          skuCode: product.skuCode,
                          productName: product.name,
                          customerNumber: phone,
                          amountCents: amount,
                          amountDisplay: nominalDisplay,
                          sellPriceCents: effectiveTotalCents,
                          sellPriceDisplay: effectiveTotalDisplay,
                          status: 'pending',
                          promoCode: appliedPromo?.promo.code,
                          discountCents: appliedPromo?.discount ?? 0,
                          discountDisplay: appliedPromo?.discountDisplay ?? '',
                          cashbackCents: appliedPromo?.cashback ?? 0,
                          cashbackDisplay: appliedPromo?.cashbackDisplay ?? '',
                          createdAt: DateTime.now(),
                        );

                        pageContext.pushReplacement('/receipt', extra: ReceiptArgs(
                          transaction: tempTx,
                          pinToExecute: pin,
                          inquiryId: inquiryId,
                          amount: product.isOpenAmount ? amount : null,
                          promoCode: appliedPromo?.promo.code,
                        ));
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSheetRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 13)),
          Text(value, style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(mockupModeProvider, (_, demo) {
      setState(() {
        _cachedEmoneyProducts = null;
        if (demo) {
          _setFormattedPhone('081380312000');
        } else {
          _phoneController.clear();
        }
        _currentStep = 0;
      });
    });

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: _currentStep > 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                onPressed: () {
                  setState(() {
                    _invalidateCheckout();
                    _currentStep--;
                    if (_currentStep == 0) {
                      _resetPhoneInput();
                    }
                  });
                },
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                onPressed: () => context.pop(),
              ),
        title: Text(
          _currentStep == 0
              ? 'E-Wallet'
              : (_currentStep == 1 ? 'Pilih Nomor Akun' : 'Nominal Top Up'),
          style: AppTypography.displayMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: _buildCurrentStepView(),
    );
  }

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 0:
        return _buildStep0HubView();
      case 1:
        return _buildStep1PhoneInputView();
      case 2:
      default:
        return _buildStep2NominalView();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // STEP 0: TAMPILAN PERSIS LIVIN' BY MANDIRI (Deretan e-Wallet Geser + Daftar Top-up)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildStep0HubView() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // Pilih penyedia e-wallet
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Pilih E-Wallet',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Deretan Tombol e-Wallet Sistem Geser Horizontal (Sesuai Screenshot Mandiri)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: _wallets.map((wallet) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: InkWell(
                        key: ValueKey('emoney_wallet_${wallet['providerCode']}'),
                        onTap: () {
                          setState(() {
                            _selectedWallet = wallet;
                            _currentStep = 1; // Pindah ke form input nomor
                            _resetPhoneInput();
                          });
                          _loadLiveEmoneyProducts();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 78,
                          height: 72,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: _buildBrandLogoPill(wallet['code'] as String),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 20),

              // 3. Garis Pemisah Abu Halus Full-Width
              Container(
                height: 8,
                width: double.infinity,
                color: const Color(0xFFF8FAFC),
              ),

              const SizedBox(height: 18),
            ],
          ),
        ),
        EwalletFavoritesSection(
          providers: {
            for (final wallet in _wallets)
              wallet['providerCode'] as String: wallet['name'] as String,
          },
          onSelected: (providerCode, customerNumber) async {
            final wallet = _wallets.firstWhere(
              (wallet) => wallet['providerCode'] == providerCode,
            );
            setState(() {
              _selectedWallet = wallet;
              _setFormattedPhone(customerNumber);
              _invalidateCheckout();
            });
            await _loadLiveEmoneyProducts();
            if (!mounted) return;
            await _continueToNominal();
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // STEP 1: Form Input Nomor Akun
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildStep1PhoneInputView() {
    final isMockup = ref.watch(mockupModeProvider);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Banner E-Wallet Terpilih
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      _buildBrandAvatarCircle(_selectedWallet['code'] as String, size: 48),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Up ${_selectedWallet['name']}',
                              style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Masukkan nomor akun terdaftar',
                              style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Kolom Input Nomor HP
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nomor Ponsel Akun', style: AppTypography.titleSmall),
                      const SizedBox(height: 8),
                      CustomTextField(
                        controller: _phoneController,
                        hint: 'Contoh: 0812-3456-7890',
                        keyboardType: TextInputType.phone,
                        inputFormatters: const [
                          IndonesianPhoneDashInputFormatter(maxDigits: 14),
                        ],
                        prefix: const Icon(Icons.phone_android_rounded, color: AppColors.textSecondary),
                        onChanged: (_) => setState(_invalidateCheckout),
                        suffix: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isMockup)
                              IconButton(
                                icon: Icon(Icons.flash_on_rounded, color: AppColors.accentEmeraldDark),
                                tooltip: 'No. Demo M-Link',
                                onPressed: () {
                                  setState(() {
                                    _setFormattedPhone('081380312000');
                                  });
                                },
                              ),
                            ContactPhoneButton(
                              onPhoneSelected: (phone) {
                                setState(() {
                                  _setFormattedPhone(phone);
                                  _invalidateCheckout();
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      if (isMockup) ...[
                        const SizedBox(height: 6),
                        Text(
                          '💡 No. uji: 081380312000 (Valid), 081380312001 (Akun Tidak Ditemukan)',
                          style: AppTypography.bodySmall.copyWith(fontSize: 10, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),

                const Spacer(),

                // Tombol Lanjutkan (Dinaikkan posisinya / bottom: 32px)
                Padding(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: CustomButton(
                    text: 'Lanjutkan',
                    isLoading: _isInquiring,
                    backgroundColor: _cleanPhone.length >= 10
                        ? AppColors.primaryNavy
                        : const Color(0xFFCBD5E1),
                    onPressed: _cleanPhone.length >= 10 && !_isInquiring
                        ? _continueToNominal
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // STEP 2: Input Nominal & Pilihan Cepat
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildStep2NominalView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kartu Penerima Terverifikasi (Hasil Inquiry)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                _buildBrandAvatarCircle(_selectedWallet['code'] as String, size: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _verifiedCustomerName.isNotEmpty
                                  ? _verifiedCustomerName
                                  : _selectedWallet['name'] as String,
                              style: AppTypography.titleMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (_verifiedCustomerName.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 10, color: Color(0xFF059669)),
                                const SizedBox(width: 3),
                                Text(
                                  'Terverifikasi',
                                  style: AppTypography.bodySmall.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_selectedWallet['name']} • ${_phoneController.text.trim()}',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Input Nominal Manual (Stitch Style — single clean container + inline validation)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Nominal Top Up', style: AppTypography.titleSmall),
                  if (_verifiedInquiryFee != null || _checkoutProduct != null)
                    Text(
                      'Admin ${CurrencyFormatter.formatCents(_verifiedInquiryFee ?? _checkoutProduct!.adminFeeCents)}',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(minHeight: 58),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _nominalErrorText != null
                        ? AppColors.error
                        : (_isNominalValid
                            ? const Color(0xFF0F766E)
                            : const Color(0xFFCBD5E1)),
                    width: (_nominalErrorText != null || _isNominalValid) ? 2 : 1.2,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Text(
                      'Rp',
                      style: AppTypography.titleLarge.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _nominalController,
                        keyboardType: TextInputType.number,
                        readOnly: _openProduct == null,
                        onChanged: _onNominalChanged,
                        style: AppTypography.titleLarge.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '0',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    if (_nominalController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.cancel_rounded, size: 18, color: AppColors.textTertiary),
                        onPressed: () {
                          _nominalController.clear();
                          setState(() {
                            _selectedDenom = null;
                          });
                        },
                      ),
                  ],
                ),
              ),
              if (_nominalErrorText != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 15, color: AppColors.error),
                    const SizedBox(width: 6),
                    Text(
                      _nominalErrorText!,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),

          const SizedBox(height: 20),

          // Pilihan Cepat Nominal Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Pilihan Cepat Nominal', style: AppTypography.titleMedium),
              if (_isLoadingProducts)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (!_isLoadingProducts && _denoms.isEmpty && _openProduct == null)
            TextButton(
              onPressed: () => _loadLiveEmoneyProducts(forceRefresh: true),
              child: const Text('Produk belum tersedia. Muat ulang'),
            ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _denoms.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
            ),
            itemBuilder: (context, index) {
              final denom = _denoms[index];
              final isSelected = _selectedDenom == denom;

              return InkWell(
                onTap: () => _selectPresetDenom(denom),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primaryNavy : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? AppColors.primaryNavy : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.5 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppColors.primaryNavy.withValues(alpha: 0.22),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      CurrencyFormatter.format(denom['amount'] as int),
                      style: AppTypography.labelMedium.copyWith(
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
              },
            ),

            const SizedBox(height: 32),

            // Tombol Lanjutkan ke Bottom Sheet (Dinaikkan posisinya / bottom: 32px)
            Padding(
              padding: const EdgeInsets.only(bottom: 32),
              child: CustomButton(
                text: 'Lanjutkan',
                backgroundColor: _isNominalValid ? AppColors.accentEmerald : const Color(0xFFCBD5E1),
                isLoading: _isInquiring,
                onPressed: _isNominalValid ? _verifyAndConfirm : null,
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HELPER WIDGETS LOGO & AVATAR BRAND (SVG ASSET RESMI ALA LIVIN' MANDIRI)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildBrandLogoPill(String code) {
    String assetPath;
    switch (code) {
      case 'SPAY':
        assetPath = 'assets/icons/shopeepay.svg';
        break;
      case 'LINKAJA':
        assetPath = 'assets/icons/linkaja.svg';
        break;
      case 'GOPAY':
        assetPath = 'assets/icons/gopay.svg';
        break;
      case 'OVO':
        assetPath = 'assets/icons/ovo.svg';
        break;
      case 'DNAP':
      default:
        assetPath = 'assets/icons/dana.svg';
        break;
    }

    return SvgPicture.asset(
      assetPath,
      height: 32,
      fit: BoxFit.contain,
    );
  }

  Widget _buildBrandAvatarCircle(String code, {double size = 52}) {
    String assetPath;
    Color bg;

    switch (code) {
      case 'SPAY':
        assetPath = 'assets/icons/shopeepay.svg';
        bg = const Color(0xFFFFF1EE);
        break;
      case 'GOPAY':
        assetPath = 'assets/icons/gopay.svg';
        bg = const Color(0xFFE0F7FA);
        break;
      case 'OVO':
        assetPath = 'assets/icons/ovo.svg';
        bg = const Color(0xFFF3E8FF);
        break;
      case 'LINKAJA':
        assetPath = 'assets/icons/linkaja.svg';
        bg = const Color(0xFFFFECEC);
        break;
      case 'DNAP':
      default:
        assetPath = 'assets/icons/dana.svg';
        bg = const Color(0xFFE0F2FE);
        break;
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: Center(
        child: SvgPicture.asset(
          assetPath,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SLIDE TO PAY BUTTON (SLIDER GESER UNTUK BAYAR ALA LIVIN' MANDIRI)
// ─────────────────────────────────────────────────────────────────────────────
class SlideToPayButton extends StatefulWidget {
  final String labelText;
  final VoidCallback onCompleted;

  const SlideToPayButton({
    super.key,
    required this.labelText,
    required this.onCompleted,
  });

  @override
  State<SlideToPayButton> createState() => _SlideToPayButtonState();
}

class _SlideToPayButtonState extends State<SlideToPayButton> {
  double _dragPosition = 0.0;
  bool _isCompleted = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final thumbSize = 48.0;
        final maxDrag = totalWidth - thumbSize - 8.0;

        return Container(
          width: totalWidth,
          height: 56,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Track Label Text
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.labelText,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF94A3B8)),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF64748B)),
                  ],
                ),
              ),

              // Draggable Thumb Button
              Positioned(
                left: _dragPosition,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    if (_isCompleted) return;
                    setState(() {
                      _dragPosition = (_dragPosition + details.delta.dx).clamp(0.0, maxDrag);
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    if (_isCompleted) return;
                    if (_dragPosition >= maxDrag * 0.75) {
                      // Geser berhasil mencapai target
                      setState(() {
                        _dragPosition = maxDrag;
                        _isCompleted = true;
                      });
                      widget.onCompleted();
                    } else {
                      // Kembali ke awal jika belum mencapai ujung
                      setState(() {
                        _dragPosition = 0.0;
                      });
                    }
                  },
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF059669), Color(0xFF047857)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
