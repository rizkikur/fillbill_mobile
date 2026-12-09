import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fillbill_mobile/core/errors/app_exception.dart';
import 'package:fillbill_mobile/features/promos/data/promo_remote_data_source.dart';
import 'package:fillbill_mobile/features/promos/data/promo_repository.dart';
import 'package:fillbill_mobile/features/promos/domain/promo_entity.dart';
import 'package:fillbill_mobile/features/promos/presentation/promo_notifier.dart';
import 'package:fillbill_mobile/features/promos/presentation/widgets/promo_checkout_section.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:fillbill_mobile/core/network/api_response.dart';

class _FakePromoRemoteDataSource implements PromoRemoteDataSource {
  final List<PromoEntity> promos;
  final PromoValidationResult? validationResult;
  final AppException? validationError;

  _FakePromoRemoteDataSource({
    this.promos = const [],
    this.validationResult,
    this.validationError,
  });

  @override
  Future<ApiResponse<List<PromoEntity>>> getPromos({
    String? type,
    int? categoryId,
  }) async {
    return ApiResponse(success: true, data: promos);
  }

  @override
  Future<ApiResponse<PromoValidationResult>> validatePromo({
    required String promoCode,
    required String skuCode,
    int? amount,
  }) async {
    if (validationError != null) throw validationError!;
    return ApiResponse(success: true, data: validationResult);
  }
}

void main() {
  group('Promo & Cashback Feature Tests', () {
    test('PromoEntity.fromJson maps all PromoResource fields', () {
      final json = {
        'id': 7,
        'code': 'HEMAT5K',
        'name': 'Diskon Rp 5.000',
        'description': 'Berlaku semua produk',
        'type': 'discount',
        'value_type': 'fixed',
        'value': 500000,
        'value_display': 'Rp 5.000',
        'max_discount': null,
        'max_discount_display': null,
        'min_transaction': 1000000,
        'min_transaction_display': 'Rp 10.000',
        'remaining_quota': 42,
        'per_user_limit': 2,
        'target_category_id': 1,
        'target_category_name': 'Pulsa',
        'starts_at': '2026-12-01T00:00:00Z',
        'ends_at': '2026-12-31T23:59:59Z',
      };

      final promo = PromoEntity.fromJson(json);
      expect(promo.id, 7);
      expect(promo.code, 'HEMAT5K');
      expect(promo.isDiscount, isTrue);
      expect(promo.isCashback, isFalse);
      expect(promo.value, 500000);
      expect(promo.valueDisplay, 'Rp 5.000');
      expect(promo.minTransaction, 1000000);
      expect(promo.remainingQuota, 42);
      expect(promo.perUserLimit, 2);
      expect(promo.targetCategoryId, 1);
      expect(promo.targetCategoryName, 'Pulsa');
      expect(promo.startsAt, isNotNull);
      expect(promo.endsAt, isNotNull);
    });

    test('PromoValidationResult.fromJson maps price breakdown', () {
      final json = {
        'promo': {
          'id': 2,
          'code': 'CASHBACK10',
          'name': 'Cashback 10%',
          'type': 'cashback',
          'value_type': 'percentage',
          'value': 1000,
          'value_display': '10%',
          'min_transaction': 2000000,
          'min_transaction_display': 'Rp 20.000',
        },
        'original_price': 5000000,
        'original_price_display': 'Rp 50.000',
        'discount': 0,
        'discount_display': 'Rp 0',
        'cashback': 500000,
        'cashback_display': 'Rp 5.000',
        'final_pay': 5000000,
        'final_pay_display': 'Rp 50.000',
      };

      final result = PromoValidationResult.fromJson(json);
      expect(result.promo.code, 'CASHBACK10');
      expect(result.promo.isCashback, isTrue);
      expect(result.originalPrice, 5000000);
      expect(result.cashback, 500000);
      expect(result.cashbackDisplay, 'Rp 5.000');
      expect(result.finalPay, 5000000);
    });

    test('PromoErrorMapper handles all 9 business error codes cleanly', () {
      const codes = [
        'PROMO_NOT_FOUND',
        'PROMO_INACTIVE',
        'PROMO_NOT_STARTED',
        'PROMO_EXPIRED',
        'PROMO_QUOTA_EXCEEDED',
        'PROMO_USER_LIMIT_REACHED',
        'PROMO_BUDGET_EXCEEDED',
        'PROMO_MIN_TRANSACTION',
        'PROMO_TARGET_MISMATCH',
      ];

      for (final code in codes) {
        expect(PromoErrorMapper.isPromoErrorCode(code), isTrue);
        final msg = PromoErrorMapper.toUserMessage(
          AppException(message: 'Server msg $code', code: code, statusCode: 422),
        );
        expect(msg, isNotEmpty);
      }
    });

    test('TransactionEntity parses promo_code, discount, and cashback fields', () {
      final tx = TransactionEntity.fromJson({
        'id': 55,
        'sku_code': 'TLS-25000',
        'product_name': 'Telkomsel 25.000',
        'customer_number': '081234567890',
        'amount': 2500000,
        'amount_display': 'Rp 25.000',
        'sell_price': 2000000,
        'sell_price_display': 'Rp 20.000',
        'promo_code': 'HEMAT5K',
        'discount': 500000,
        'discount_display': 'Rp 5.000',
        'cashback': 100000,
        'cashback_display': 'Rp 1.000',
        'status': 'success',
      });

      expect(tx.promoCode, 'HEMAT5K');
      expect(tx.discountCents, 500000);
      expect(tx.discountDisplay, 'Rp 5.000');
      expect(tx.cashbackCents, 100000);
      expect(tx.cashbackDisplay, 'Rp 1.000');
    });

    test('PromoValidationNotifier validates and handles errors', () async {
      final fakeRepo = PromoRepository(
        _FakePromoRemoteDataSource(
          validationError: const AppException(
            message: 'Promo kedaluwarsa',
            code: 'PROMO_EXPIRED',
            statusCode: 422,
          ),
        ),
      );
      final notifier = PromoValidationNotifier(fakeRepo);

      final emptyRes = await notifier.validate(promoCode: '  ', skuCode: 'TLS-10000');
      expect(emptyRes, isNull);
      expect(notifier.state.errorMessage, isNotNull);

      final failRes = await notifier.validate(promoCode: 'OLD', skuCode: 'TLS-10000');
      expect(failRes, isNull);
      expect(notifier.state.errorMessage, contains('berakhir'));
    });

    testWidgets('ReceiptScreen displays promo code, discount, and cashback', (tester) async {
      final tx = TransactionEntity(
        id: 10,
        referenceNo: 'TRX-10',
        skuCode: 'TLS-25000',
        productName: 'Telkomsel 25.000',
        customerNumber: '081234567890',
        amountCents: 2500000,
        amountDisplay: 'Rp 25.000',
        sellPriceCents: 2000000,
        sellPriceDisplay: 'Rp 20.000',
        status: 'success',
        promoCode: 'HEMAT5K',
        discountCents: 500000,
        discountDisplay: 'Rp 5.000',
        cashbackCents: 250000,
        cashbackDisplay: 'Rp 2.500',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: ReceiptScreen(transaction: tx),
          ),
        ),
      );

      expect(find.text('Kode Promo'), findsOneWidget);
      expect(find.text('HEMAT5K'), findsOneWidget);
      expect(find.text('Diskon Promo'), findsOneWidget);
      expect(find.text('- Rp. 5.000'), findsOneWidget);
      expect(find.text('Cashback'), findsOneWidget);
      expect(find.text('+ Rp. 2.500'), findsOneWidget);
    });

    testWidgets('PromoCheckoutSection renders applied promo and clears on remove', (tester) async {
      PromoValidationResult? current = PromoValidationResult(
        promo: const PromoEntity(
          id: 1,
          code: 'HEMAT5K',
          name: 'Potongan Rp 5.000',
          type: 'discount',
          valueType: 'fixed',
          value: 500000,
          valueDisplay: 'Rp 5.000',
        ),
        originalPrice: 2500000,
        originalPriceDisplay: 'Rp 25.000',
        discount: 500000,
        discountDisplay: 'Rp 5.000',
        cashback: 0,
        cashbackDisplay: 'Rp 0',
        finalPay: 2000000,
        finalPayDisplay: 'Rp 20.000',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            promoRepositoryProvider.overrideWithValue(
              PromoRepository(_FakePromoRemoteDataSource()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: PromoCheckoutSection(
                skuCode: 'TLS-25000',
                amountCents: 2500000,
                appliedPromo: current,
                onPromoChanged: (val) => current = val,
              ),
            ),
          ),
        ),
      );

      expect(find.text('HEMAT5K'), findsOneWidget);
      expect(find.text('Hemat Rp. 5.000'), findsOneWidget);

      await tester.tap(find.byTooltip('Hapus promo'));
      expect(current, isNull);
    });
  });
}
