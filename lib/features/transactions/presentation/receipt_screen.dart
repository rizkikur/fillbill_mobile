import 'dart:async';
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
import '../../../core/widgets/dashed_divider.dart';
import '../../../core/widgets/status_badge.dart';
import '../../favorites/domain/favorite_destination.dart';
import '../../favorites/domain/favorite_service.dart';
import '../../favorites/presentation/favorite_providers.dart';
import '../../products/presentation/product_notifier.dart';
import '../../promos/domain/promo_entity.dart';
import '../../wallet/presentation/wallet_notifier.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/payment_recovery_store.dart';
import '../domain/transaction_entity.dart';
import 'pin_dialog.dart';
import 'transaction_notifier.dart';

class ReceiptArgs {
  final TransactionEntity transaction;
  final String? pinToExecute;
  final int? inquiryId;
  final int? amount;
  final String? promoCode;
  final PendingPayment? pendingPayment;

  const ReceiptArgs({
    required this.transaction,
    this.pinToExecute,
    this.inquiryId,
    this.amount,
    this.promoCode,
    this.pendingPayment,
  });
}

class ReceiptScreen extends ConsumerStatefulWidget {
  final TransactionEntity transaction;
  final String? pinToExecute;
  final int? inquiryId;
  final int? amount;
  final String? promoCode;
  final PendingPayment? pendingPayment;

  const ReceiptScreen({
    super.key,
    required this.transaction,
    this.pinToExecute,
    this.inquiryId,
    this.amount,
    this.promoCode,
    this.pendingPayment,
  });

  @override
  ConsumerState<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _PendingPaymentExists implements Exception {
  final PendingPayment payment;
  const _PendingPaymentExists(this.payment);
}

class _ReceiptScreenState extends ConsumerState<ReceiptScreen> with SingleTickerProviderStateMixin {
  late TransactionEntity _currentTx;
  late final int _paymentModeRevision;
  late final String _paymentKey = ref.read(transactionRepositoryProvider).generateIdempotencyKey();
  PendingPayment? _pending;
  bool _isCheckingRecovery = false;
  bool _isSubmitting = false;
  bool _isRetryPromptOpen = false;
  StreamSubscription<TransactionEntity>? _pollingSub;
  bool _isManualRefreshing = false;
  bool _isSavingFavorite = false;
  bool _savedFavoriteLocally = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _currentTx = widget.transaction;
    _pending = widget.pendingPayment;
    _paymentModeRevision = AppConfig.mockupRevision;

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Jika dipanggil dengan PIN, eksekusi pembayaran di background struk (Zero-Wait Transition)
    // Gunakan addPostFrameCallback agar tidak memodifikasi Riverpod provider saat widget tree sedang build (initState)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pending != null) {
        _lookupPendingPayment();
      } else if (widget.pinToExecute != null && widget.pinToExecute!.isNotEmpty) {
        _executeInitialPayment(widget.pinToExecute!, widget.inquiryId);
      } else if (_isProcessing && _currentTx.id > 0) {
        _startBackgroundPolling();
      }
    });
  }

  @override
  void dispose() {
    _pollingSub?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  bool get _isProcessing =>
      _currentTx.status.toLowerCase() == 'pending' ||
      _currentTx.status.toLowerCase() == 'processing';

  bool get _isUnconfirmed => _currentTx.status == 'unconfirmed';

  bool get _isSuccess => _currentTx.status.toLowerCase() == 'success';

  bool get _isRefunded => _currentTx.status.toLowerCase() == 'refunded';

  bool get _isFailed => const {'failed', 'failure', 'cancelled', 'refunded'}
      .contains(_currentTx.status.toLowerCase());

  void _showPendingPayment(PendingPayment payment) {
    if (!mounted) return;
    setState(() {
      _pending = payment;
      _currentTx = payment.preview.copyWith(status: 'unconfirmed');
    });
  }

  Future<void> _clearRecovery(
    PaymentRecoveryStore store,
    String scope,
    String key,
  ) async {
    try {
      await store.clear(scope, key);
    } catch (_) {
      // A later status lookup can reconcile a record that could not be removed.
    }
    if (mounted) ref.invalidate(pendingPaymentProvider);
  }

  void _showTransaction(TransactionEntity transaction) {
    if (!mounted) return;
    setState(() {
      _pending = null;
      _currentTx = transaction;
    });
    if (_isSuccess) {
      _triggerSuccessRefresh();
    } else if (_isProcessing && transaction.id > 0) {
      _startBackgroundPolling();
    }
  }

  Future<void> _executeInitialPayment(String pin, int? inquiryId) async {
    if (_isSubmitting || _paymentModeRevision != AppConfig.mockupRevision) return;
    final demo = AppConfig.isMockupEnabled;
    final scope = demo ? null : ref.read(paymentRecoveryScopeProvider);
    final store = ref.read(paymentRecoveryStoreProvider);
    final recovery = _pending;
    final attempt = recovery ?? PendingPayment(
      key: _paymentKey,
      preview: _currentTx,
      inquiryId: inquiryId,
      amount: widget.amount ?? (_currentTx.amountCents > 0 ? _currentTx.amountCents : null),
    );
    var persisted = recovery != null;
    var preparedToSubmit = false;

    setState(() => _isSubmitting = true);
    try {
      if (!demo && scope == null) {
        throw const AppException(message: 'Masuk kembali sebelum melakukan pembayaran.');
      }
      if (scope != null && recovery == null) {
        final saved = await store.read(scope);
        if (!mounted) return;
        if (saved != null) throw _PendingPaymentExists(saved);
      }
      if (!mounted || _paymentModeRevision != AppConfig.mockupRevision) return;

      final realTx = await ref.read(transactionExecutionProvider.notifier).submitPayment(
        skuCode: attempt.preview.skuCode,
        customerNumber: attempt.preview.customerNumber,
        inquiryId: attempt.inquiryId,
        amount: attempt.amount,
        promoCode: attempt.preview.promoCode ?? widget.promoCode,
        pin: pin,
        idempotencyKey: attempt.key,
        beforeSubmit: scope == null ? null : () async {
          if (!mounted || ref.read(paymentRecoveryScopeProvider) != scope) {
            throw const AppException(message: 'Sesi pembayaran berubah.');
          }
          final saved = await store.reserve(scope, attempt);
          if (mounted) ref.invalidate(pendingPaymentProvider);
          if (saved.key != attempt.key) throw _PendingPaymentExists(saved);
          persisted = true;
          if (!mounted || ref.read(paymentRecoveryScopeProvider) != scope) {
            throw const AppException(message: 'Sesi pembayaran berubah.');
          }
          preparedToSubmit = true;
        },
      );

      if (scope != null) await _clearRecovery(store, scope, attempt.key);
      _showTransaction(realTx);
    } catch (error) {
      if (error is _PendingPaymentExists) {
        _showPendingPayment(error.payment);
        return;
      }
      final code = error is AppException ? error.code : null;
      final serverRejected = preparedToSubmit && (const {
        'INQUIRY_REQUIRED',
        'INQUIRY_EXPIRED',
        'INQUIRY_AMOUNT_MISMATCH',
        'OPEN_AMOUNT_OUT_OF_RANGE',
        'INSUFFICIENT_BALANCE',
        'PRODUCT_NOT_FOUND',
        'PRODUCT_INACTIVE',
        'VALIDATION_ERROR',
      }.contains(code) || PromoErrorMapper.isPromoErrorCode(code));
      if (persisted && scope != null && serverRejected) {
        await _clearRecovery(store, scope, attempt.key);
      }
      if (!mounted) return;
      if (!demo && (error is PaymentOutcomeUnknown || (persisted && !serverRejected))) {
        _showPendingPayment(attempt);
        if (error is! PaymentOutcomeUnknown) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error is AppException ? error.message : error.toString())),
          );
        }
      } else {
        setState(() {
          _pending = null;
          _currentTx = _currentTx.copyWith(
            status: 'failed',
            failureReason: error is AppException ? error.message : error.toString(),
          );
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<bool> _lookupPendingPayment() async {
    final pending = _pending;
    if (pending == null || _isCheckingRecovery || _isSubmitting) return false;
    if (AppConfig.isMockupEnabled) return true;
    final scope = ref.read(paymentRecoveryScopeProvider);
    if (scope == null || _paymentModeRevision != AppConfig.mockupRevision) return false;
    final store = ref.read(paymentRecoveryStoreProvider);
    final client = ref.read(dioClientProvider);

    setState(() => _isCheckingRecovery = true);
    try {
      final saved = await store.read(scope);
      if (!mounted || ref.read(paymentRecoveryScopeProvider) != scope ||
          saved?.key != pending.key) {
        return false;
      }
      final found = await findSubmittedPayment(client, pending.key);
      if (!mounted || ref.read(paymentRecoveryScopeProvider) != scope) return false;
      if (found == null) return saved?.key == pending.key;
      await _clearRecovery(store, scope, pending.key);
      _showTransaction(found);
      return false;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Status belum dapat dicek. Tarik layar untuk mencoba lagi.'),
        ));
      }
      return false;
    } finally {
      if (mounted) setState(() => _isCheckingRecovery = false);
    }
  }

  Future<void> _retryUnconfirmedPayment() async {
    if (_isSubmitting || _isRetryPromptOpen || _isCheckingRecovery ||
        _paymentModeRevision != AppConfig.mockupRevision) {
      return;
    }
    _isRetryPromptOpen = true;
    try {
      if (!await _lookupPendingPayment() || !mounted) return;
      final pin = await PinDialog.show(context);
      if (mounted && pin != null && pin.length == 6) {
        await _executeInitialPayment(pin, widget.inquiryId);
      }
    } finally {
      _isRetryPromptOpen = false;
    }
  }

  void _startBackgroundPolling() {
    if (_currentTx.id <= 0) return;
    _pollingSub?.cancel();
    final repo = ref.read(transactionRepositoryProvider);
    _pollingSub = repo.pollTransactionStatus(_currentTx.id).listen((updatedTx) {
      if (mounted) {
        setState(() {
          _currentTx = updatedTx;
        });

        if (updatedTx.status.toLowerCase() == 'success') {
          _triggerSuccessRefresh();
        }
      }
    });
  }

  Future<void> _refreshStatusManually() async {
    if (_isUnconfirmed) {
      await _lookupPendingPayment();
      return;
    }
    if (_isManualRefreshing || _currentTx.id <= 0) return;
    setState(() => _isManualRefreshing = true);

    try {
      final repo = ref.read(transactionRepositoryProvider);
      final fresh = await repo.getDetail(_currentTx.id);
      if (fresh != null && mounted) {
        setState(() {
          _currentTx = fresh;
        });

        if (fresh.status.toLowerCase() == 'success') {
          _triggerSuccessRefresh();
        }
      }
    } catch (_) {
      // Abaikan jika error jaringan saat pull refresh
    } finally {
      if (mounted) {
        setState(() => _isManualRefreshing = false);
      }
    }
  }

  void _triggerSuccessRefresh() {
    // Refresh saldo dompet dan riwayat mutasi setelah frame selesai
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(homeNotifierProvider.notifier).fetchDashboard();
      ref.read(walletNotifierProvider.notifier).fetchMutations();
      ref.read(transactionHistoryProvider.notifier).fetchHistory();
    });
  }

  Future<void> _saveCurrentToFavorite(
    int accountId,
    FavoriteService service,
    String? providerCode,
  ) async {
    if (_isSavingFavorite) return;
    setState(() => _isSavingFavorite = true);

    try {
      await ref.read(favoriteRepositoryProvider).save(
            service: service.code,
            providerCode: providerCode,
            customerNumber: service.cleanNumber(_currentTx.customerNumber),
            label: null,
          );
      if (!mounted) return;
      refreshFavorites(ref, accountId, service);
      setState(() {
        _isSavingFavorite = false;
        _savedFavoriteLocally = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor berhasil disimpan ke Favorit.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingFavorite = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppException ? error.message : 'Gagal menyimpan ke favorit.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sn = _currentTx.effectiveSerialNumber;
    final isPlnToken = _currentTx.isPlnToken;
    final hasSn = sn != '-';
    final isMockup = ref.watch(mockupModeProvider);
    final accountId = ref.watch(
      authNotifierProvider.select((auth) => auth.user?.id),
    );
    final favService = _isSuccess
        ? FavoriteService.fromTransaction(
            categoryCode: _currentTx.productCategoryCode,
            skuCode: _currentTx.skuCode,
            productName: _currentTx.productName,
          )
        : null;
    final favFeed = (!isMockup && accountId != null && favService != null)
        ? ref.watch(favoriteFeedProvider((accountId, favService)))
        : null;
    final favItems = favFeed?.items ?? const <FavoriteDestination>[];
    final cleanedCustomerNumber = favService?.cleanNumber(_currentTx.customerNumber) ?? '';
    final isAlreadyFavorited = _savedFavoriteLocally ||
        (favService != null &&
            favItems.any(
              (item) =>
                  favService.cleanNumber(item.customerNumber) ==
                  cleanedCustomerNumber,
            ));
    final inferredProvider = favService?.inferProviderCode(
      skuCode: _currentTx.skuCode,
      productName: _currentTx.productName,
    );
    final canSaveFavorite = _isSuccess &&
        !isMockup &&
        accountId != null &&
        favService != null &&
        favFeed != null &&
        !favFeed.isLoading &&
        !isAlreadyFavorited &&
        favService.isValidNumber(cleanedCustomerNumber) &&
        (favService.providers.isEmpty || inferredProvider != null);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: Text(
          _isProcessing
              ? 'Status Transaksi'
              : _isSuccess
                  ? 'Bukti Transaksi Resmi'
                  : 'Rincian Transaksi',
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Tutup ke Beranda',
            icon: const Icon(Icons.close),
            onPressed: () => context.go('/home'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStatusManually,
        color: AppColors.primaryNavy,
        backgroundColor: AppColors.surfaceWhite,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            children: [
              // Banner petunjuk drag untuk refresh jika transaksi masih diproses
              if (_isProcessing)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.swipe_down_rounded, size: 16, color: AppColors.textPrimary),
                      const SizedBox(width: 8),
                      Text(
                        'Tarik layar ke bawah untuk cek status terbaru',
                        style: AppTypography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

              // Kartu Slip Struk Transaksi
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: [
                    // Icon Status Dinamis
                    _buildStatusIcon(),

                    const SizedBox(height: 16),

                    // Judul Status
                    _buildStatusTitle(),

                    const SizedBox(height: 4),

                    if (_isFailed)
                      Text('Total pesanan', style: AppTypography.bodySmall),
                    Text(
                      CurrencyFormatter.clean(_currentTx.sellPriceDisplay),
                      style: AppTypography.displayMedium.copyWith(
                        color: AppColors.primaryNavy,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Badge Status
                    StatusBadge(status: _currentTx.status),

                    const SizedBox(height: 20),
                    const DashedDivider(color: Color(0xFFCBD5E1), dashWidth: 5, dashSpace: 4),
                    const SizedBox(height: 20),

                    // Rincian Transaksi
                    _buildRow('Nama Produk', _currentTx.productName),
                    _buildRow('Nomor Tujuan', _currentTx.customerNumber),
                    _buildRow('Waktu Transaksi', _formatDate(_currentTx.createdAt)),
                    _buildRow(
                      'No. Referensi Transaksi',
                      _currentTx.displayId,
                    ),
                    if (_isSuccess &&
                        _currentTx.providerRef != null &&
                        _currentTx.providerRef!.isNotEmpty &&
                        _currentTx.providerRef != '-' &&
                        _currentTx.providerRef != sn)
                      _buildRow('No. Ref Supplier', _currentTx.providerRef!),
                    if (_currentTx.promoCode != null &&
                        _currentTx.promoCode!.isNotEmpty)
                      _buildRow('Kode Promo', _currentTx.promoCode!),
                    if (_currentTx.discountCents > 0)
                      _buildRow(
                        'Diskon Promo',
                        '- ${CurrencyFormatter.clean(_currentTx.discountDisplay.isNotEmpty ? _currentTx.discountDisplay : CurrencyFormatter.formatCents(_currentTx.discountCents))}',
                      ),
                    if (_currentTx.cashbackCents > 0)
                      _buildRow(
                        'Cashback',
                        '+ ${CurrencyFormatter.clean(_currentTx.cashbackDisplay.isNotEmpty ? _currentTx.cashbackDisplay : CurrencyFormatter.formatCents(_currentTx.cashbackCents))}',
                      ),

                    const SizedBox(height: 18),
                    const DashedDivider(color: Color(0xFFCBD5E1), dashWidth: 5, dashSpace: 4),
                    const SizedBox(height: 18),

                    // Kotak SN (Jika Sukses & Ada SN) ATAU Kotak Status Proses
                    if (hasSn) ...[
                      _buildSerialBox(sn),
                      const SizedBox(height: 16),
                    ] else if (isPlnToken && _isSuccess) ...[
                      const Text('Token listrik belum tersedia. Tarik layar ke bawah untuk cek ulang.'),
                      const SizedBox(height: 16),
                    ] else if (_isProcessing) ...[
                      _buildProcessingBox(),
                      const SizedBox(height: 16),
                    ] else if (_isFailed) ...[
                      _buildFailedBox(),
                      const SizedBox(height: 16),
                    ],

                    Text(
                      _isUnconfirmed
                          ? 'Hasil pembayaran belum diterima. Percobaan ini bisa dilanjutkan dari Beranda atau Riwayat.'
                          : _isProcessing
                          ? 'Transaksi Anda aman. Anda dapat menutup halaman ini kapan saja dan memantau statusnya di menu Riwayat.'
                          : _isSuccess
                          ? 'Simpan struk ini sebagai bukti transaksi.'
                          : 'Simpan nomor referensi jika kamu perlu menghubungi bantuan.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Tombol-Tombol Aksi
              if (_isSuccess) ...[
                CustomButton(
                  text: 'Bagikan Struk ke WhatsApp',
                  icon: Icons.share,
                  backgroundColor: AppColors.accentEmerald,
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Membuka WhatsApp untuk membagikan bukti transaksi...'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                CustomButton(
                  text: 'Cetak ke Printer Bluetooth',
                  icon: Icons.print,
                  isOutlined: true,
                  textColor: AppColors.primaryNavy,
                  onPressed: () {
                    _showBluetoothPrinterDialog(context);
                  },
                ),
                if (canSaveFavorite) ...[
                  const SizedBox(height: 12),
                  CustomButton(
                    text: _isSavingFavorite
                        ? 'Menyimpan Favorit...'
                        : 'Simpan ke Favorit',
                    icon: Icons.star_outline_rounded,
                    isOutlined: true,
                    textColor: const Color(0xFFB45309),
                    onPressed: _isSavingFavorite
                        ? null
                        : () => _saveCurrentToFavorite(
                              accountId,
                              favService,
                              inferredProvider,
                            ),
                  ),
                ],
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => context.go('/home'),
                  child: Text(
                    'Kembali ke Beranda',
                    style: AppTypography.labelLarge.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ] else ...[
                if (_isUnconfirmed) ...[
                  CustomButton(
                    text: 'Kirim Ulang Pembayaran Ini',
                    onPressed: _isSubmitting || _isCheckingRecovery || _paymentModeRevision != AppConfig.mockupRevision
                        ? null
                        : _retryUnconfirmedPayment,
                  ),
                  const SizedBox(height: 12),
                ],
                // Transaksi Sedang Diproses / Gagal:
                // Tidak ada tombol redundan "Cek Status" (otomatis polling background & pull-to-refresh)
                CustomButton(
                  text: 'Kembali ke Beranda',
                  icon: Icons.home_rounded,
                  backgroundColor: AppColors.primaryNavy,
                  onPressed: () => context.go('/home'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusIcon() {
    if (_isSuccess) {
      return Container(
        height: 64,
        width: 64,
        decoration: BoxDecoration(
          color: AppColors.accentMint,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check_circle, color: AppColors.accentEmeraldDark, size: 40),
      );
    } else if (_isFailed) {
      return Container(
        height: 64,
        width: 64,
        decoration: BoxDecoration(
          color: AppColors.errorBg,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.cancel, color: AppColors.error, size: 40),
      );
    } else {
      // Pending / Processing
      return ScaleTransition(
        scale: _pulseAnimation,
        child: Container(
          height: 64,
          width: 64,
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.hourglass_top_rounded, color: const Color(0xFFD97706), size: 36),
        ),
      );
    }
  }

  Widget _buildStatusTitle() {
    if (_isUnconfirmed) {
      return Text('Pembayaran Belum Terkonfirmasi', style: AppTypography.titleLarge);
    }
    if (_isSuccess) {
      return Text('Transaksi Berhasil!', style: AppTypography.titleLarge);
    } else if (_isFailed) {
      return Text(
        _isRefunded ? 'Dana Dikembalikan' : 'Transaksi Gagal',
        style: AppTypography.titleLarge.copyWith(color: AppColors.error),
      );
    } else {
      return Text(
        'Transaksi Sedang Diproses',
        style: AppTypography.titleLarge.copyWith(color: const Color(0xFFD97706)),
      );
    }
  }

  Widget _buildProcessingBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD97706)),
              ),
              const SizedBox(width: 8),
              Text(
                'Pesanan Sedang Diproses',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFB45309),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Transaksi Anda sedang dalam proses. Nomor Seri (SN) akan otomatis tampil di sini setelah selesai.',
            style: AppTypography.bodySmall.copyWith(
              color: const Color(0xFF92400E),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFailedBox() {
    final reason = _currentTx.failureReason?.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: AppColors.error),
              const SizedBox(width: 8),
              Text(
                _isRefunded ? 'Pengembalian Dana' : 'Keterangan Kegagalan',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reason != null && reason.isNotEmpty && reason != '-'
                ? reason
                : _isRefunded
                ? 'Dana transaksi sudah dikembalikan ke saldo FillBill.'
                : 'Pesanan tidak berhasil diproses.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.error, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            'Cek riwayat mutasi di menu Dompet untuk melihat perubahan saldo.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSerialBox(String sn) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _currentTx.isPlnToken
                    ? 'TOKEN LISTRIK PLN (20 DIGIT)'
                    : 'NOMOR SERI / SN',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: sn));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _currentTx.isPlnToken
                            ? 'Token PLN berhasil disalin!'
                            : 'Nomor Seri / SN berhasil disalin!',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                child: Row(
                  children: [
                    Icon(Icons.copy, size: 14, color: AppColors.accentEmeraldDark),
                    const SizedBox(width: 4),
                    Text(
                      'Salin',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.accentEmeraldDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            sn,
            style: AppTypography.titleLarge.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w800,
              color: AppColors.primaryNavy,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.bodySmall),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '09 Nov 2026, 11:30';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showBluetoothPrinterDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.bluetooth_searching, color: AppColors.primaryNavy),
              const SizedBox(width: 8),
              Text('Pilih Printer Bluetooth', style: AppTypography.titleMedium),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.print, color: AppColors.accentEmeraldDark),
                title: const Text('Thermal Printer 58mm'),
                subtitle: const Text('Status: Siap Cetak (Terhubung)'),
                onTap: () {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Struk kasir berhasil dicetak!')),
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Batal'),
            ),
          ],
        );
      },
    );
  }
}
