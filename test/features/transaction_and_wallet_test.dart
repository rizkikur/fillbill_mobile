import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:fillbill_mobile/features/wallet/domain/wallet_entity.dart';

void main() {
  group('Transaction & Wallet Entities Test Suite', () {
    test('TransactionEntity serialization and field mapping', () {
      final json = {
        'id': 101,
        'user_id': 1,
        'product': {'name': 'Telkomsel Data 10GB', 'sku_code': 'TD10GB'},
        'customer_number': '081234567890',
        'sell_price': 52000,
        'sell_price_display': 'Rp 52.000',
        'status': 'success',
        'provider_ref': 'SN1234567890',
        'created_at': '2026-11-09T11:30:00Z',
      };

      final tx = TransactionEntity.fromJson(json);
      expect(tx.id, 101);
      expect(tx.status, 'success');
      expect(tx.sellPriceDisplay, 'Rp 52.000');
      expect(tx.providerRef, 'SN1234567890');
      expect(tx.productName, 'Telkomsel Data 10GB');
      expect(tx.customerNumber, '081234567890');
    });

    test(
      'TransactionEntity prioritizes serial_number over provider_ref in effectiveSerialNumber',
      () {
        final json = {
          'id': 102,
          'product_name': 'PLN Token Rp 20.000',
          'customer_number': '12000000001',
          'sell_price_display': 'Rp 20.500',
          'status': 'success',
          'provider_ref': 'REF-MLINK-99120',
          'serial_number': '3797-4760-0161-1083-4669',
        };

        final tx = TransactionEntity.fromJson(json);
        expect(tx.providerRef, 'REF-MLINK-99120');
        expect(tx.serialNumber, '3797-4760-0161-1083-4669');
        expect(tx.effectiveSerialNumber, '3797-4760-0161-1083-4669');
      },
    );

    test('PLN token requires the canonical 20-digit serial number', () {
      final json = {
        'status': 'success',
        'product': {
          'name': 'Listrik Prabayar',
          'sku_code': 'DEMO',
          'category': {'code': 'token_listrik'},
        },
        'provider_ref': '1234-5678-9012-3456-7890',
        'token': '1234-5678-9012-3456-7890',
      };

      final missing = TransactionEntity.fromJson(json);
      expect(missing.isPlnToken, isTrue);
      expect(missing.effectiveSerialNumber, '-');
      expect(
        missing.copyWith(serialNumber: 'REF-99120').effectiveSerialNumber,
        '-',
      );
      expect(
        TransactionEntity.fromJson({
          ...json,
          'serial_number': '3797-4760-0161-1083-4669',
        }).effectiveSerialNumber,
        '3797-4760-0161-1083-4669',
      );
    });

    test('Only a successful order can expose a serial number', () {
      final tx = TransactionEntity.fromJson({
        'sku_code': 'TSEL10K',
        'status': 'failed',
        'provider_ref': '3',
        'serial_number': '3',
      });

      for (final status in ['failed', 'cancelled', 'refunded', 'processing']) {
        expect(tx.copyWith(status: status).effectiveSerialNumber, '-');
      }
      final success = TransactionEntity.fromJson({
        'sku_code': 'TSEL10K',
        'status': 'success',
        'provider_ref': '3',
      });
      expect(success.effectiveSerialNumber, '-');
      expect(success.copyWith(serialNumber: ' 12345678 ').effectiveSerialNumber,
          '12345678');
    });

    testWidgets('Failed airtime receipt shows the reason and hides the SN', (
      tester,
    ) async {
      final tx = TransactionEntity.fromJson({
        'id': 101,
        'reference_no': 'TRX-101',
        'sku_code': 'TSEL10K',
        'product_name': 'Telkomsel Pulsa 10.000',
        'customer_number': '081380312001',
        'sell_price_display': 'Rp 10.750',
        'status': 'failed',
        'provider_ref': '3',
        'failure_reason': 'Nomor tujuan tidak valid.',
      });

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp(home: ReceiptScreen(transaction: tx))),
      );

      expect(find.text('Transaksi Gagal'), findsOneWidget);
      expect(find.text('Total pesanan'), findsOneWidget);
      expect(find.text('Nomor tujuan tidak valid.'), findsOneWidget);
      expect(find.text('TRX-101'), findsOneWidget);
      expect(find.text('3'), findsNothing);
      expect(find.text('NOMOR SERI / SN'), findsNothing);
      expect(find.text('No. Ref Supplier'), findsNothing);
    });

    test('InquiryEntity serialization', () {
      final json = {
        'id': 99,
        'product': {'name': 'PLN Prepaid 50k', 'sku_code': 'PLNPRE50'},
        'customer_number': '14234567890',
        'amount': 50000,
        'amount_display': 'Rp 50.000',
        'admin_fee': 1500,
        'admin_fee_display': 'Rp 1.500',
        'status': 'success',
        'expires_at': '2026-11-09T12:00:00Z',
      };

      final inq = InquiryEntity.fromJson(json);
      expect(inq.id, 99);
      expect(inq.productName, 'PLN Prepaid 50k');
      expect(inq.skuCode, 'PLNPRE50');
      expect(inq.amountDisplay, 'Rp 50.000');
      expect(inq.adminFeeDisplay, 'Rp 1.500');
    });

    test('WalletMutationEntity serialization', () {
      final json = {
        'id': 201,
        'type': 'credit',
        'amount': 100000,
        'amount_display': '+Rp 100.000',
        'balance_after': 150000,
        'balance_after_display': 'Rp 150.000',
        'reference_type': 'topup',
        'note': 'Top Up Saldo via BCA VA',
        'created_at': '2026-11-09T10:00:00Z',
      };

      final mutation = WalletMutationEntity.fromJson(json);
      expect(mutation.id, 201);
      expect(mutation.type, 'credit');
      expect(mutation.amountDisplay, '+Rp 100.000');
      expect(mutation.referenceType, 'topup');
      expect(mutation.note, 'Top Up Saldo via BCA VA');
    });
  });
}
