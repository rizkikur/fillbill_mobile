import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../../../core/widgets/dashed_divider.dart';
import '../../promos/domain/promo_entity.dart';
import '../../promos/presentation/widgets/promo_checkout_section.dart';
import '../../transactions/domain/transaction_entity.dart';
import '../../transactions/presentation/pin_dialog.dart';
import '../../transactions/presentation/receipt_screen.dart';
import 'product_notifier.dart';

class PlnTransactionScreen extends ConsumerStatefulWidget {
  final String initialType; // 'token' or 'tagihan'

  const PlnTransactionScreen({super.key, this.initialType = 'token'});

  @override
  ConsumerState<PlnTransactionScreen> createState() =>
      _PlnTransactionScreenState();
}

class _PlnTransactionScreenState extends ConsumerState<PlnTransactionScreen> {
  late String _activeType;
  final TextEditingController _meterController = TextEditingController();

  static const _demoTokens = <Map<String, dynamic>>[
    {
      'name': 'PLN Token Rp 20.000',
      'sku': 'PLN20',
      'price': 20500,
      'priceDisplay': 'Rp 20.500'
    },
    {
      'name': 'PLN Token Rp 50.000',
      'sku': 'PLN50',
      'price': 50500,
      'priceDisplay': 'Rp 50.500'
    },
    {
      'name': 'PLN Token Rp 100.000',
      'sku': 'PLN100',
      'price': 100500,
      'priceDisplay': 'Rp 100.500'
    },
    {
      'name': 'PLN Token Rp 200.000',
      'sku': 'PLN200',
      'price': 200500,
      'priceDisplay': 'Rp 200.500'
    },
    {
      'name': 'PLN Token Rp 500.000',
      'sku': 'PLN500',
      'price': 500500,
      'priceDisplay': 'Rp 500.500'
    },
    {
      'name': 'PLN Token Rp 1.000.000',
      'sku': 'PLN1000',
      'price': 1000500,
      'priceDisplay': 'Rp 1.000.500'
    },
  ];

  List<Map<String, dynamic>> _plnTokens = [];
  bool _isLoadingCatalog = false;
  int _catalogRevision = 0;
  int _inquiryRevision = 0;
  bool _isPaymentPromptOpen = false;

  Map<String, dynamic>? _selectedToken;
  bool _isInquiring = false;

  // State Inquiry Token (Prabayar)
  bool _tokenConfirmationOpen = false;

  // State Inquiry Tagihan (Pascabayar)
  Map<String, dynamic>? _postpaidInquiryResult;
  String? _postpaidInquiryError;
  PromoValidationResult? _appliedPostpaidPromo;

  /// Validasi nomor meter/ID Pelanggan: harus angka dan panjang 11 - 12 digit
  bool get _isMeterValid {
    final text = _meterController.text.trim();
    return RegExp(r'^\d{11,12}$').hasMatch(text);
  }

  @override
  void initState() {
    super.initState();
    _activeType = widget.initialType;
    if (ref.read(mockupModeProvider)) {
      _meterController.text = '12000000001';
    }
    _loadTokens();
  }

  Future<void> _loadTokens() async {
    final revision = ++_catalogRevision;
    final isMockup = ref.read(mockupModeProvider);
    setState(() {
      _plnTokens = isMockup ? _demoTokens : [];
      _isLoadingCatalog = !isMockup;
    });
    if (isMockup) return;

    final repo = ref.read(productRepositoryProvider);
    final items = await repo.getProducts(category: 'token_listrik');
    if (!mounted || revision != _catalogRevision) return;
    setState(() {
      _isLoadingCatalog = false;
      _plnTokens = items
          .where((p) => p.isActive)
          .map((p) => {
                'name': p.name,
                'sku': p.skuCode,
                'price': p.sellPriceCents ~/ 100,
                'priceDisplay': p.sellPriceDisplay,
              })
          .toList();
    });
  }

  void _clearInquiry() {
    _inquiryRevision++;
    _isInquiring = false;
    _selectedToken = null;
    _postpaidInquiryResult = null;
    _postpaidInquiryError = null;
    _appliedPostpaidPromo = null;
  }

  bool _isCurrentInquiry(int revision, String meterNo, String type) =>
      mounted &&
      revision == _inquiryRevision &&
      _activeType == type &&
      _meterController.text.trim() == meterNo;

  Future<String?> _confirmInquiry(
    Map<String, dynamic> inquiry,
    int revision,
    String type,
  ) async {
    final meterNo = inquiry['idpel'] as String;
    if (_isPaymentPromptOpen || !_isCurrentInquiry(revision, meterNo, type))
      return null;
    final expiresAt = inquiry['expiresAt'] as DateTime?;
    bool isExpired() => expiresAt != null && !expiresAt.isAfter(DateTime.now());

    void expireInquiry() {
      setState(_clearInquiry);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Inquiry sudah kedaluwarsa. Silakan cek ulang.')),
      );
    }

    if (isExpired()) {
      expireInquiry();
      return null;
    }
    _isPaymentPromptOpen = true;
    try {
      final pin = await PinDialog.show(context);
      if (!_isCurrentInquiry(revision, meterNo, type)) return null;
      if (isExpired()) {
        expireInquiry();
        return null;
      }
      return pin?.length == 6 ? pin : null;
    } finally {
      _isPaymentPromptOpen = false;
    }
  }

  @override
  void dispose() {
    _meterController.dispose();
    super.dispose();
  }

  Future<void> _onTokenSelected(Map<String, dynamic> token) async {
    final meterNo = _meterController.text.trim();
    if (_tokenConfirmationOpen || _isPaymentPromptOpen || !_isMeterValid)
      return;

    FocusScope.of(context).unfocus();
    final revision = ++_inquiryRevision;
    setState(() {
      _selectedToken = token;
      _tokenConfirmationOpen = true;
    });
    try {
      await _showTokenConfirmationSheet(token, meterNo, revision);
    } finally {
      if (mounted) {
        setState(() {
          _tokenConfirmationOpen = false;
          _selectedToken = null;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _loadTokenInquiry(
    String sku,
    String meterNo,
  ) async {
    final isMockup = ref.read(mockupModeProvider);
    try {
      final result = await ref
          .read(productRepositoryProvider)
          .inquireProduct(skuCode: sku, customerNumber: meterNo);
      final id = result['id'];
      if (result['customer_number'] != meterNo || id is! int || id <= 0) {
        throw const AppException(
          message: 'Nomor meter hasil pengecekan tidak sesuai.',
          statusCode: 422,
        );
      }
      return {
        'id': id,
        'idpel': meterNo,
        'name': result['customer_name'] ?? '-',
        'tarif': result['tariff_power'] ?? '-',
        'expiresAt': DateTime.tryParse(result['expires_at']?.toString() ?? ''),
      };
    } catch (error) {
      if (error is AppException && error.statusCode != null) rethrow;
      if (isMockup) {
        if (meterNo == '12000000000') {
          throw const AppException(message: 'Nomor meter tidak ditemukan.');
        }
        if (meterNo == '12000000004') {
          throw const AppException(
            message: 'Layanan PLN sedang mengalami gangguan.',
          );
        }
        return {
          'id': 999,
          'idpel': meterNo,
          'name': 'MAHAYANA GARBILEKA 01',
          'tarif': 'R1 / 2200 VA',
        };
      }
      throw const AppException(
        message:
            'Data pelanggan belum bisa dimuat. Periksa koneksi, lalu coba lagi.',
      );
    }
  }

  Future<void> _showTokenConfirmationSheet(
    Map<String, dynamic> token,
    String meterNo,
    int revision,
  ) async {
    Future<Map<String, dynamic>> requestInquiry() {
      final response = _loadTokenInquiry(token['sku'] as String, meterNo);
      // A fast failure can arrive before the sheet's FutureBuilder subscribes.
      response.ignore();
      return response;
    }

    var inquiry = requestInquiry();
    var confirmed = false;
    PromoValidationResult? appliedPromo;
    final accepted = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final priceDisplay = CurrencyFormatter.clean(
          token['priceDisplay'] ?? 'Rp ${token['price']}',
        );
        final basePriceCents = (token['price'] as int? ?? 0) * 100;

        return StatefulBuilder(
          builder: (context, setSheetState) => FutureBuilder<Map<String, dynamic>>(
            future: inquiry,
            builder: (context, snapshot) {
              final isCurrent = _isCurrentInquiry(revision, meterNo, 'token');
              final isLoading =
                  snapshot.connectionState != ConnectionState.done;
              final result = snapshot.data;
              final expiresAt = result?['expiresAt'] as DateTime?;
              final expired =
                  expiresAt != null && !expiresAt.isAfter(DateTime.now());
              final inquiryData = isCurrent && !isLoading && !expired
                  ? result
                  : null;
              final effectiveTotalDisplay = appliedPromo != null
                  ? CurrencyFormatter.clean(appliedPromo!.finalPayDisplay)
                  : priceDisplay;

              return Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: SafeArea(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Drag Handle
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),

                        // Header Popup
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.bolt,
                                color: Colors.orange,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Konfirmasi Pembelian Token',
                                    style: AppTypography.titleMedium.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Periksa data pelanggan sebelum membayar',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () => Navigator.pop(sheetContext),
                            ),
                          ],
                        ),

                        const Divider(height: 24, color: AppColors.borderLight),

                        // 1. DATA AKUN / PELANGGAN
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.verified_user_rounded,
                                        color: AppColors.accentEmeraldDark,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'DATA PELANGGAN PLN',
                                        style: AppTypography.bodySmall.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accentEmeraldDark,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (inquiryData != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentMint,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Terverifikasi',
                                        style: AppTypography.bodySmall.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accentEmeraldDark,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _buildRow('No. Meter / IDPEL', meterNo),
                              if (inquiryData != null) ...[
                                _buildRow(
                                  'Nama Pelanggan',
                                  inquiryData['name'],
                                ),
                                _buildRow('Tarif / Daya', inquiryData['tarif']),
                              ] else if (isLoading && isCurrent) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Memeriksa data pelanggan PLN...',
                                  style: AppTypography.bodySmall,
                                ),
                                const SizedBox(height: 8),
                                const LinearProgressIndicator(),
                              ] else ...[
                                const SizedBox(height: 8),
                                Text(
                                  !isCurrent
                                      ? 'Nomor meter atau mode berubah. Tutup konfirmasi untuk memilih ulang.'
                                      : expired
                                      ? 'Pengecekan sudah kedaluwarsa. Silakan coba lagi.'
                                      : snapshot.error is AppException
                                      ? (snapshot.error as AppException).message
                                      : 'Data pelanggan belum bisa dimuat.',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                                if (isCurrent)
                                  TextButton(
                                    onPressed: () {
                                      setSheetState(() {
                                        inquiry = requestInquiry();
                                      });
                                    },
                                    child: const Text('Coba lagi'),
                                  ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 2. RINCIAN PEMBAYARAN
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.receipt_rounded,
                                    color: AppColors.primaryNavy,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'RINCIAN PEMBAYARAN',
                                    style: AppTypography.bodySmall.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryNavy,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _buildRow('Produk', token['name']),
                              _buildRow('Harga Token', priceDisplay),
                              _buildRow('Biaya Admin', 'Gratis (Rp 0)'),
                              if (appliedPromo != null)
                                PromoBreakdownRows(
                                  promoResult: appliedPromo!,
                                  rowBuilder: _buildRow,
                                ),
                              const SizedBox(height: 6),
                              const DashedDivider(
                                color: Color(0xFFCBD5E1),
                                dashWidth: 5,
                                dashSpace: 4,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total Bayar',
                                    style: AppTypography.titleSmall.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    effectiveTotalDisplay,
                                    style: AppTypography.titleLarge.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.accentEmeraldDark,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        if (inquiryData != null)
                          PromoCheckoutSection(
                            skuCode: token['sku'] as String,
                            amountCents: basePriceCents > 0
                                ? basePriceCents
                                : null,
                            appliedPromo: appliedPromo,
                            onPromoChanged: (res) =>
                                setSheetState(() => appliedPromo = res),
                          ),

                        const SizedBox(height: 20),

                        // Tombol Bayar Sekarang
                        CustomButton(
                          text: 'Bayar Sekarang',
                          backgroundColor: AppColors.primaryNavy,
                          onPressed: inquiryData == null
                              ? null
                              : () {
                                  if (confirmed ||
                                      !_isCurrentInquiry(
                                        revision,
                                        meterNo,
                                        'token',
                                      ))
                                    return;
                                  confirmed = true;
                                  Navigator.pop(sheetContext, inquiryData);
                                },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    if (accepted != null && _isCurrentInquiry(revision, meterNo, 'token')) {
      await _executeTokenPayment(
        token,
        accepted,
        revision,
        appliedPromo: appliedPromo,
      );
    }
  }

  Future<void> _executeTokenPayment(
    Map<String, dynamic> token,
    Map<String, dynamic> inquiryData,
    int revision, {
    PromoValidationResult? appliedPromo,
  }) async {
    final pin = await _confirmInquiry(inquiryData, revision, 'token');
    if (pin != null && mounted) {
      final meterNo = inquiryData['idpel'] as String;
      final priceInt = (token['price'] as int? ?? 0);
      final cleanPrice = CurrencyFormatter.clean(
          token['priceDisplay'] ?? 'Rp ${token['price']}');
      final baseCents = priceInt * 100;
      final effectiveTotalCents = appliedPromo?.finalPay ?? baseCents;
      final effectiveTotalDisplay = appliedPromo != null
          ? CurrencyFormatter.clean(appliedPromo.finalPayDisplay)
          : cleanPrice;

      final tempTx = TransactionEntity(
        id: 0,
        skuCode: token['sku'],
        productName: token['name'] ?? 'Token PLN ${token['sku']}',
        customerNumber: meterNo,
        amountCents: baseCents,
        amountDisplay: cleanPrice,
        sellPriceCents: effectiveTotalCents,
        sellPriceDisplay: effectiveTotalDisplay,
        status: 'pending',
        providerRef: null,
        promoCode: appliedPromo?.promo.code,
        discountCents: appliedPromo?.discount ?? 0,
        discountDisplay: appliedPromo?.discountDisplay ?? '',
        cashbackCents: appliedPromo?.cashback ?? 0,
        cashbackDisplay: appliedPromo?.cashbackDisplay ?? '',
        createdAt: DateTime.now(),
      );

      context.pushReplacement(
        '/receipt',
        extra: ReceiptArgs(
          transaction: tempTx,
          pinToExecute: pin,
          inquiryId: inquiryData['id'] as int?,
          promoCode: appliedPromo?.promo.code,
        ),
      );
    }
  }

  void _inquirePostpaidBill(String idpel) async {
    if (_isInquiring || _isPaymentPromptOpen) return;
    if (!_isMeterValid || idpel != _meterController.text.trim()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan 11-12 digit ID Pelanggan PLN')),
      );
      return;
    }

    final revision = ++_inquiryRevision;
    setState(() {
      _isInquiring = true;
      _postpaidInquiryError = null;
      _postpaidInquiryResult = null;
    });

    final isMockup = ref.read(mockupModeProvider);

    try {
      final repo = ref.read(productRepositoryProvider);
      var sku = 'PLNPOST';
      if (!isMockup) {
        final products = await repo.getProducts(
            category: 'tagihan_listrik', type: 'postpaid');
        if (!_isCurrentInquiry(revision, idpel, 'tagihan')) return;
        final active = products
            .where((product) => product.isActive && product.skuCode.isNotEmpty);
        final preferred =
            active.where((product) => product.skuCode == sku).firstOrNull;
        final product = preferred ?? (active.length == 1 ? active.first : null);
        if (product == null) {
          throw const AppException(
              message: 'Produk tagihan PLN belum tersedia.', statusCode: 422);
        }
        sku = product.skuCode;
      }
      final result =
          await repo.inquireProduct(skuCode: sku, customerNumber: idpel);

      if (!_isCurrentInquiry(revision, idpel, 'tagihan')) return;
      final amount = result['amount'];
      final fee = result['admin_fee'];
      final total = result['total_amount'];
      if (result['id'] is! int ||
          result['customer_number'] != idpel ||
          amount is! int ||
          amount <= 0 ||
          fee is! int ||
          fee < 0 ||
          total != amount + fee) {
        throw const AppException(
            message: 'Data tagihan PLN tidak valid.', statusCode: 422);
      }
      setState(() {
        _isInquiring = false;
        _postpaidInquiryResult = {
          'id': result['id'],
          'sku': sku,
          'idpel': idpel,
          'name': result['customer_name'] ?? '-',
          'tarif':
              result['tariff_power'] ?? result['raw']?['data']?['daya'] ?? '-',
          'periode': result['raw']?['bill_period'] ?? 'Bulan Berjalan',
          'standMeter': result['raw']?['stand_meter'] ?? '-',
          'tagihan': CurrencyFormatter.formatCents(amount),
          'admin': CurrencyFormatter.formatCents(fee),
          'total': CurrencyFormatter.formatCents(amount + fee),
          'amountCents': amount,
          'totalCents': amount + fee,
          'expiresAt':
              DateTime.tryParse(result['expires_at']?.toString() ?? ''),
        };
      });
    } catch (e) {
      if (!_isCurrentInquiry(revision, idpel, 'tagihan')) return;
      setState(() => _isInquiring = false);

      if (e is AppException && e.statusCode != null) {
        setState(() {
          _postpaidInquiryError = e.message;
        });
        return;
      }

      if (isMockup) {
        if (idpel == '12000000000') {
          setState(() {
            _postpaidInquiryError =
                'Inquiry PLN gagal [RC: 007]: Gagal - Nomor tidak ditemukan';
          });
          return;
        }
        setState(() {
          _postpaidInquiryResult = {
            'id': 999,
            'sku': 'PLNPOST',
            'idpel': idpel,
            'name': 'MAHAYANA GARBILEKA',
            'tarif': 'R1 / 2200 VA',
            'periode': 'Nov 2026',
            'standMeter': '014820 - 015140 (320 kWh)',
            'tagihan': 'Rp 245.800',
            'admin': 'Rp 2.500',
            'total': 'Rp 248.300',
            'amountCents': 24580000,
            'totalCents': 24830000,
          };
        });
      } else {
        setState(() {
          _postpaidInquiryError =
              'Tagihan tidak ditemukan atau koneksi ke backend gagal (${AppConfig.instance.apiBaseUrl}).';
        });
      }
    }
  }

  Future<void> _handlePostpaidPayment() async {
    final inquiry = _postpaidInquiryResult;
    if (inquiry == null) return;

    final pin = await _confirmInquiry(inquiry, _inquiryRevision, 'tagihan');
    if (pin != null && mounted) {
      final applied = _appliedPostpaidPromo;
      final baseTotalCents = inquiry['totalCents'] as int;
      final effectiveTotalCents = applied?.finalPay ?? baseTotalCents;
      final effectiveTotalDisplay = applied != null
          ? CurrencyFormatter.clean(applied.finalPayDisplay)
          : CurrencyFormatter.clean(inquiry['total']);

      final tempTx = TransactionEntity(
        id: 0,
        skuCode: inquiry['sku'] as String,
        productName:
            'Tagihan Listrik PLN (${inquiry['name'] ?? inquiry['idpel']})',
        customerNumber: inquiry['idpel'],
        amountCents: inquiry['amountCents'] as int,
        amountDisplay: CurrencyFormatter.clean(inquiry['tagihan']),
        sellPriceCents: effectiveTotalCents,
        sellPriceDisplay: effectiveTotalDisplay,
        status: 'pending',
        providerRef: null,
        promoCode: applied?.promo.code,
        discountCents: applied?.discount ?? 0,
        discountDisplay: applied?.discountDisplay ?? '',
        cashbackCents: applied?.cashback ?? 0,
        cashbackDisplay: applied?.cashbackDisplay ?? '',
        createdAt: DateTime.now(),
      );

      context.pushReplacement(
        '/receipt',
        extra: ReceiptArgs(
          transaction: tempTx,
          pinToExecute: pin,
          inquiryId: inquiry['id'] as int?,
          amount: inquiry['amountCents'] as int,
          promoCode: applied?.promo.code,
        ),
      );
    }
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.bodySmall),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style:
                  AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(mockupModeProvider, (_, next) {
      setState(() {
        _clearInquiry();
        _meterController.text = next ? '12000000001' : '';
      });
      _loadTokens();
    });

    final isMockup = ref.watch(mockupModeProvider);
    final meterText = _meterController.text.trim();
    final isMeterValid = _isMeterValid;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const Text('Listrik PLN'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tab Switcher: Token vs Tagihan
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _activeType = 'token';
                          _clearInquiry();
                          if (isMockup) {
                            _meterController.text = '12000000001';
                          } else {
                            _meterController.clear();
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _activeType == 'token'
                              ? AppColors.primaryNavy
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'Token Listrik (Prabayar)',
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _activeType == 'token'
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _activeType = 'tagihan';
                          _clearInquiry();
                          if (isMockup) {
                            _meterController.text = '12000000001';
                          } else {
                            _meterController.clear();
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _activeType == 'tagihan'
                              ? AppColors.primaryNavy
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'Tagihan Listrik (Pascabayar)',
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _activeType == 'tagihan'
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Card Input No Meter / IDPEL
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isMeterValid
                      ? AppColors.accentEmeraldDark
                      : AppColors.borderLight,
                  width: isMeterValid ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _activeType == 'token'
                            ? 'No. Meter / ID Pelanggan'
                            : 'ID Pelanggan (IDPEL)',
                        style: AppTypography.titleSmall,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isMeterValid
                              ? AppColors.accentMint
                              : Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isMeterValid ? Icons.check_circle : Icons.bolt,
                              size: 14,
                              color: isMeterValid
                                  ? AppColors.accentEmeraldDark
                                  : Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isMeterValid
                                  ? '11-12 Digit Sesuai'
                                  : 'PLN Prabayar',
                              style: AppTypography.bodySmall.copyWith(
                                color: isMeterValid
                                    ? AppColors.accentEmeraldDark
                                    : Colors.orange.shade800,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CustomTextField(
                    controller: _meterController,
                    hint: isMockup
                        ? 'Contoh: 12000000001'
                        : 'Masukkan 11-12 digit No. Meter / IDPEL',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                    ],
                    prefix:
                        const Icon(Icons.pin, color: AppColors.textSecondary),
                    onChanged: (_) => setState(_clearInquiry),
                    suffix: isMockup
                        ? IconButton(
                            icon:
                                const Icon(Icons.flash_on, color: Colors.amber),
                            tooltip: 'Pakai ID Pelanggan Tester M-Link',
                            onPressed: () {
                              setState(() {
                                _meterController.text = '12000000001';
                                _clearInquiry();
                              });
                            },
                          )
                        : null,
                  ),
                  if (isMockup) ...[
                    const SizedBox(height: 8),
                    Text(
                      '💡 No. uji M-Link: 12000000001 (Sukses Token), 12000000000 (Gagal)',
                      style: AppTypography.bodySmall.copyWith(
                          fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ═══════════════════════════════════════════════════════════════════
            // BAGIAN TOKEN LISTRIK (PRABAYAR)
            // ═══════════════════════════════════════════════════════════════════
            if (_activeType == 'token') ...[
              // VALIDASI: Produk HANYA muncul jika nomor meter sudah 11-12 digit angka!
              if (!isMeterValid) ...[
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primaryNavy.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.dialpad_rounded,
                            size: 30, color: AppColors.primaryNavy),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Masukkan Nomor Meter / IDPEL',
                        style: AppTypography.titleMedium
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meterText.isEmpty
                            ? 'Ketik 11-12 digit No. Meter PLN di atas untuk menampilkan daftar pilihan nominal token listrik.'
                            : 'No. Meter harus 11-12 digit angka.\n(Saat ini baru terisi ${meterText.length} digit)',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: meterText.isEmpty
                              ? AppColors.textSecondary
                              : Colors.orange.shade800,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Text('Pilih Nominal Token', style: AppTypography.titleMedium),
                const SizedBox(height: 12),

                if (_isLoadingCatalog)
                  const Center(child: CircularProgressIndicator())
                else if (_plnTokens.isEmpty)
                  Column(
                    children: [
                      const Text('Katalog token PLN belum tersedia.'),
                      TextButton(
                          onPressed: _loadTokens,
                          child: const Text('Muat ulang')),
                    ],
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _plnTokens.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.6,
                    ),
                    itemBuilder: (context, index) {
                      final token = _plnTokens[index];
                      final isSelected = _selectedToken == token;

                      return InkWell(
                        onTap:
                            _tokenConfirmationOpen ? null : () => _onTokenSelected(token),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.accentMint.withValues(alpha: 0.3)
                                : AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.accentEmeraldDark
                                  : AppColors.borderLight,
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: AppColors.accentEmeraldDark
                                          .withValues(alpha: 0.12),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(token['name'], style: AppTypography.titleSmall),
                              const SizedBox(height: 4),
                              Text(
                                token['priceDisplay'],
                                style: AppTypography.titleMedium.copyWith(
                                  color: AppColors.accentEmeraldDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                const SizedBox(height: 20),

              ],
            ] else ...[
              // ═════════════════════════════════════════════════════════════════
              // BAGIAN TAGIHAN LISTRIK (PASCABAYAR)
              // ═════════════════════════════════════════════════════════════════
              CustomButton(
                text: 'Cek Tagihan Listrik',
                isLoading: _isInquiring,
                backgroundColor: isMeterValid
                    ? AppColors.primaryNavy
                    : AppColors.borderLight,
                textColor:
                    isMeterValid ? Colors.white : AppColors.textSecondary,
                onPressed:
                    isMeterValid ? () => _inquirePostpaidBill(meterText) : null,
              ),

              const SizedBox(height: 20),

              if (_postpaidInquiryError != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppColors.error, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _postpaidInquiryError!,
                          style: AppTypography.bodySmall
                              .copyWith(color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              if (_postpaidInquiryResult != null) ...[
                // Hasil Rincian Tagihan Listrik
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color:
                            AppColors.accentEmeraldDark.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Rincian Tagihan Listrik',
                              style: AppTypography.titleMedium),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.accentMint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Belum Lunas',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.accentEmeraldDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      _buildRow('ID Pelanggan',
                          _postpaidInquiryResult!['idpel'] ?? '-'),
                      _buildRow('Nama Pelanggan',
                          _postpaidInquiryResult!['name'] ?? '-'),
                      _buildRow('Tarif / Daya',
                          _postpaidInquiryResult!['tarif'] ?? '-'),
                      _buildRow(
                          'Periode', _postpaidInquiryResult!['periode'] ?? '-'),
                      _buildRow('Stand Meter',
                          _postpaidInquiryResult!['standMeter'] ?? '-'),
                      const SizedBox(height: 12),
                      const Divider(height: 1, color: AppColors.borderLight),
                      const SizedBox(height: 16),
                      Text(
                        'Detail Pembayaran',
                        style: AppTypography.titleLarge
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      _buildRow(
                          'Tagihan Listrik',
                          CurrencyFormatter.clean(
                              _postpaidInquiryResult!['tagihan'] ?? '0')),
                      _buildRow(
                          'Biaya Transaksi',
                          CurrencyFormatter.clean(
                              _postpaidInquiryResult!['admin'] ?? '0')),
                      if (_appliedPostpaidPromo != null)
                        PromoBreakdownRows(
                          promoResult: _appliedPostpaidPromo!,
                          rowBuilder: _buildRow,
                        ),
                      const SizedBox(height: 12),
                      PromoCheckoutSection(
                        skuCode: (_postpaidInquiryResult!['sku'] as String?) ??
                            'PLNPOST',
                        amountCents:
                            _postpaidInquiryResult!['amountCents'] as int?,
                        appliedPromo: _appliedPostpaidPromo,
                        onPromoChanged: (res) =>
                            setState(() => _appliedPostpaidPromo = res),
                      ),
                      const SizedBox(height: 14),
                      const DashedDivider(
                          color: Color(0xFFCBD5E1), dashWidth: 5, dashSpace: 4),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total Pembayaran',
                              style: AppTypography.titleMedium
                                  .copyWith(fontWeight: FontWeight.w600)),
                          Text(
                            _appliedPostpaidPromo != null
                                ? CurrencyFormatter.clean(
                                    _appliedPostpaidPromo!.finalPayDisplay)
                                : CurrencyFormatter.clean(
                                    _postpaidInquiryResult!['total'] ?? '0'),
                            style: AppTypography.titleLarge.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentEmeraldDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      CustomButton(
                        text: 'Bayar Tagihan Sekarang',
                        backgroundColor: AppColors.primaryNavy,
                        onPressed: _handlePostpaidPayment,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
