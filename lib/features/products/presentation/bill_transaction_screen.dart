import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
import '../domain/product_entity.dart';
import 'product_notifier.dart';

class BillTransactionScreen extends ConsumerStatefulWidget {
  final String service; // 'pdam' or 'bpjs'

  const BillTransactionScreen({super.key, this.service = 'pdam'});

  @override
  ConsumerState<BillTransactionScreen> createState() =>
      _BillTransactionScreenState();
}

class _BillTransactionScreenState extends ConsumerState<BillTransactionScreen> {
  final TextEditingController _customerNumberController =
      TextEditingController();

  bool get _isPdam => widget.service == 'pdam';
  List<ProductEntity> _products = const [];
  ProductEntity? _selectedProduct;
  bool _isLoadingCatalog = false;
  bool _isInquiring = false;
  bool _pinOpen = false;
  int _catalogRevision = 0;
  int _inquiryRevision = 0;
  ({InquiryEntity inquiry, String name, String period})? _bill;
  PromoValidationResult? _appliedPromo;

  @override
  void initState() {
    super.initState();
    final demo = ref.read(mockupModeProvider);
    if (demo) _fillDemoNumber();
    _loadCatalog(demo);
  }

  void _fillDemoNumber() {
    _customerNumberController.text = _isPdam
        ? '0189028371'
        : '8888801234567890';
  }

  Future<void> _loadCatalog(bool demo) async {
    final revision = ++_catalogRevision;
    setState(() {
      _products = const [];
      _selectedProduct = null;
      _isLoadingCatalog = true;
      _clearInquiry();
    });

    final products = demo
        ? [
            ProductEntity.fromJson({
              'sku_code': _isPdam ? 'PDAM_KOTA' : 'BPJSKES',
              'name': _isPdam ? 'PDAM Demo' : 'BPJS Kesehatan Demo',
              'product_type': 'postpaid',
            }),
          ]
        : await ref
              .read(productRepositoryProvider)
              .getProducts(category: widget.service, type: 'postpaid');
    if (!mounted || revision != _catalogRevision) return;
    setState(() {
      _products = products
          .where((p) => p.isActive && p.skuCode.isNotEmpty)
          .toList();
      _selectedProduct = _products.length == 1 ? _products.single : null;
      _isLoadingCatalog = false;
    });
  }

  void _clearInquiry() {
    _inquiryRevision++;
    _isInquiring = false;
    _bill = null;
    _appliedPromo = null;
  }

  @override
  void dispose() {
    _customerNumberController.dispose();
    super.dispose();
  }

  Future<void> _checkBill() async {
    final product = _selectedProduct;
    final number = _customerNumberController.text.trim();
    if (product == null || _isInquiring || _pinOpen) return;
    if (number.length < 6) {
      _showMessage('Masukkan nomor pelanggan yang valid.');
      return;
    }

    final revision = ++_inquiryRevision;
    setState(() => _isInquiring = true);
    try {
      final demo = ref.read(mockupModeProvider);
      final data = demo
          ? _demoInquiry(product, number)
          : await ref
                .read(productRepositoryProvider)
                .inquireProduct(
                  skuCode: product.skuCode,
                  customerNumber: number,
                );
      if (!mounted || revision != _inquiryRevision) return;

      final inquiry = InquiryEntity.fromJson(data);
      final amount = data['amount'];
      final fee = data['admin_fee'];
      if (inquiry.id <= 0 ||
          inquiry.customerNumber != number ||
          (inquiry.skuCode.isNotEmpty && inquiry.skuCode != product.skuCode) ||
          inquiry.status != 'success' ||
          amount is! int ||
          amount <= 0 ||
          fee is! int ||
          fee < 0 ||
          data['total_amount'] != amount + fee) {
        throw const AppException(
          message: 'Data tagihan tidak valid. Silakan cek ulang.',
        );
      }

      final raw = data['raw'];
      setState(() {
        _bill = (
          inquiry: inquiry,
          name: data['customer_name']?.toString() ?? '-',
          period: raw is Map ? raw['bill_period']?.toString() ?? '-' : '-',
        );
      });
    } catch (error) {
      if (!mounted || revision != _inquiryRevision) return;
      _showMessage(
        error is AppException
            ? error.message
            : 'Tagihan belum dapat diperiksa. Coba lagi.',
      );
    } finally {
      if (mounted && revision == _inquiryRevision) {
        setState(() => _isInquiring = false);
      }
    }
  }

  Map<String, dynamic> _demoInquiry(ProductEntity product, String number) {
    final amount = _isPdam ? 8640000 : 30000000;
    const fee = 250000;
    return {
      'id': 999,
      'product': {'sku_code': product.skuCode, 'name': product.name},
      'customer_number': number,
      'customer_name': 'Pelanggan Demo',
      'amount': amount,
      'admin_fee': fee,
      'total_amount': amount + fee,
      'status': 'success',
    };
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _rejectExpired(InquiryEntity inquiry) {
    final expiry = inquiry.expiresAt;
    if (expiry == null || expiry.isAfter(DateTime.now())) return false;
    setState(_clearInquiry);
    _showMessage('Inquiry sudah kedaluwarsa. Silakan cek ulang.');
    return true;
  }

  Future<void> _payBill() async {
    final product = _selectedProduct;
    final inquiry = _bill?.inquiry;
    if (product == null ||
        inquiry == null ||
        _pinOpen ||
        _rejectExpired(inquiry)) {
      return;
    }
    final revision = _inquiryRevision;

    _pinOpen = true;
    try {
      final pin = await PinDialog.show(context);
      if (!mounted ||
          revision != _inquiryRevision ||
          pin == null ||
          pin.length != 6) {
        return;
      }
      if (_rejectExpired(inquiry)) return;

      final total = inquiry.amountCents + inquiry.adminFeeCents;
      final applied = _appliedPromo;
      final effectiveTotalCents = applied?.finalPay ?? total;
      final effectiveTotalDisplay = applied != null
          ? CurrencyFormatter.clean(applied.finalPayDisplay)
          : CurrencyFormatter.formatCents(total);
      context.pushReplacement(
        '/receipt',
        extra: ReceiptArgs(
          transaction: TransactionEntity(
            id: 0,
            skuCode: product.skuCode,
            productName: product.name,
            customerNumber: inquiry.customerNumber,
            amountCents: inquiry.amountCents,
            amountDisplay: CurrencyFormatter.formatCents(inquiry.amountCents),
            sellPriceCents: effectiveTotalCents,
            sellPriceDisplay: effectiveTotalDisplay,
            status: 'pending',
            promoCode: applied?.promo.code,
            discountCents: applied?.discount ?? 0,
            discountDisplay: applied?.discountDisplay ?? '',
            cashbackCents: applied?.cashback ?? 0,
            cashbackDisplay: applied?.cashbackDisplay ?? '',
            createdAt: DateTime.now(),
          ),
          pinToExecute: pin,
          inquiryId: inquiry.id,
          amount: inquiry.amountCents,
          promoCode: applied?.promo.code,
        ),
      );
    } finally {
      _pinOpen = false;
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
              style: AppTypography.bodyLarge.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(mockupModeProvider, (_, demo) {
      if (demo) {
        _fillDemoNumber();
      } else {
        _customerNumberController.clear();
      }
      _loadCatalog(demo);
    });

    final isPdam = _isPdam;
    final bill = _bill;
    final pageTitle = isPdam ? 'Tagihan PDAM Air' : 'BPJS Kesehatan';

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(title: Text(pageTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoadingCatalog)
              const Center(child: CircularProgressIndicator())
            else if (_products.isEmpty)
              Row(
                children: [
                  const Expanded(child: Text('Produk tagihan belum tersedia.')),
                  TextButton(
                    onPressed: () => _loadCatalog(ref.read(mockupModeProvider)),
                    child: const Text('Muat ulang'),
                  ),
                ],
              ),
            if (_products.isNotEmpty && (isPdam || _products.length > 1)) ...[
              Text(
                isPdam ? 'Wilayah / Perumda PDAM' : 'Produk BPJS',
                style: AppTypography.titleSmall,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ProductEntity>(
                    value: _selectedProduct,
                    hint: const Text('Pilih produk'),
                    isExpanded: true,
                    icon: Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.primaryNavy,
                    ),
                    items: _products.map((item) {
                      return DropdownMenuItem<ProductEntity>(
                        value: item,
                        child: Text(
                          item.name,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedProduct = val;
                          _clearInquiry();
                        });
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],

            // Input Nomor Pelanggan
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isPdam
                        ? 'Nomor Pelanggan / No. Sambungan'
                        : 'Nomor Virtual Account / No. Peserta BPJS',
                    style: AppTypography.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  CustomTextField(
                    controller: _customerNumberController,
                    hint: isPdam
                        ? 'Contoh: 0189028371'
                        : 'Contoh: 8888801234567890',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(50),
                    ],
                    onChanged: (_) => setState(_clearInquiry),
                    prefix: Icon(
                      isPdam ? Icons.water_drop : Icons.health_and_safety,
                      color: isPdam ? Colors.blue : Colors.green,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Tombol Cek Tagihan jika belum di-inquiry
            if (bill == null) ...[
              CustomButton(
                text: 'Cek Rincian Tagihan',
                isLoading: _isInquiring,
                backgroundColor: AppColors.primaryNavy,
                onPressed: _selectedProduct == null ? null : _checkBill,
              ),
            ] else ...[
              // Lembar Rincian Tagihan
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.accentEmeraldDark.withValues(alpha: 0.3),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            pageTitle,
                            style: AppTypography.titleMedium,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentMint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Tagihan Siap Bayar',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.accentEmeraldDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _buildRow(
                      'Penyedia Layanan',
                      _selectedProduct?.name ?? '-',
                    ),
                    _buildRow('Nomor Pelanggan', bill.inquiry.customerNumber),
                    _buildRow('Nama Pelanggan', bill.name),
                    _buildRow('Periode Tagihan', bill.period),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.borderLight),
                    const SizedBox(height: 16),
                    Text(
                      'Detail Pembayaran',
                      style: AppTypography.titleLarge.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildRow(
                      'Harga',
                      CurrencyFormatter.formatCents(bill.inquiry.amountCents),
                    ),
                    _buildRow(
                      'Biaya Transaksi',
                      CurrencyFormatter.formatCents(bill.inquiry.adminFeeCents),
                    ),
                    if (_appliedPromo != null)
                      PromoBreakdownRows(
                        promoResult: _appliedPromo!,
                        rowBuilder: _buildRow,
                      ),
                    const SizedBox(height: 12),
                    if (_selectedProduct != null)
                      PromoCheckoutSection(
                        skuCode: _selectedProduct!.skuCode,
                        amountCents: bill.inquiry.amountCents,
                        appliedPromo: _appliedPromo,
                        onPromoChanged: (res) =>
                            setState(() => _appliedPromo = res),
                      ),
                    const SizedBox(height: 14),
                    const DashedDivider(
                      color: Color(0xFFCBD5E1),
                      dashWidth: 5,
                      dashSpace: 4,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Pembayaran',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _appliedPromo != null
                              ? CurrencyFormatter.clean(
                                  _appliedPromo!.finalPayDisplay,
                                )
                              : CurrencyFormatter.formatCents(
                                  bill.inquiry.amountCents +
                                      bill.inquiry.adminFeeCents,
                                ),
                          style: AppTypography.titleLarge.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentEmeraldDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      text: 'Bayar Tagihan Sekarang',
                      backgroundColor: AppColors.primaryNavy,
                      onPressed: _payBill,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
