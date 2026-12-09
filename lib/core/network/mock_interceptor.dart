import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../utils/currency_formatter.dart';

class MockInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!AppConfig.isMockupEnabled) {
      handler.next(options);
      return;
    }

    final data = _getMockResponse(options.path, options.method, options.data);
    if (data == null) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Fitur ini belum tersedia dalam mode demo.',
        ),
      );
      return;
    }

    if (data['success'] == false) {
      handler.reject(
        DioException.badResponse(
          statusCode: 422,
          requestOptions: options,
          response: Response(
            requestOptions: options,
            statusCode: 422,
            data: data,
          ),
        ),
      );
      return;
    }

    handler.resolve(
      Response(requestOptions: options, statusCode: 200, data: data),
    );
  }

  Map<String, dynamic>? _getMockResponse(
    String path,
    String method,
    Object? body,
  ) {
    if (path == '/transactions' && method == 'GET') {
      return {'success': true, 'data': <Object>[]};
    }
    if (method == 'POST' &&
        (path == '/security/pin' || path == '/auth/logout')) {
      return {'success': true};
    }
    if (method == 'POST' && path == '/auth/otp') {
      return {
        'success': true,
        'message': 'Kode OTP berhasil dikirim ke nomor Anda',
        'data': {
          'phone': body is Map ? body['phone'] : null,
          'otp': '123456',
          'expires_in': 300,
        },
      };
    }

    if (method == 'POST' &&
        (path == '/auth/login' || path == '/auth/verify-register')) {
      if (body is! Map || body['code'] != '123456') {
        return {'success': false, 'message': 'Kode OTP demo tidak sesuai.'};
      }
      return {
        'success': true,
        'message': 'Autentikasi berhasil',
        'data': {
          'token': 'demo_token_${DateTime.now().millisecondsSinceEpoch}',
          'user': {
            'id': 1,
            'name': 'Budi Santoso',
            'phone': '+6281234567890',
            'email': 'budi@example.com',
            'tier': {'name': 'end_user', 'label': 'End User'},
            'is_verified': true,
          },
        },
      };
    }

    if (method == 'POST' && path == '/auth/register') {
      return {
        'success': true,
        'message': 'Pendaftaran berhasil',
        'data': {
          'user': {
            'id': 1,
            'name': 'Budi Santoso',
            'phone': '+6281234567890',
            'email': 'budi@example.com',
            'tier': {'name': 'end_user', 'label': 'End User'},
            'is_verified': true,
          },
        },
      };
    }

    if (method == 'GET' && path == '/auth/me') {
      return {
        'success': true,
        'data': {
          'id': 1,
          'name': 'Budi Santoso',
          'phone': '+6281234567890',
          'email': 'budi@example.com',
          'tier': {'name': 'end_user', 'label': 'End User'},
          'is_verified': true,
        },
      };
    }

    if (method == 'POST' && path == '/security/pin/challenge') {
      return {
        'success': true,
        'message': 'Challenge PIN (Demo Fallback)',
        'data': {
          'challenge_id':
              'CHALLENGE-DEMO-${DateTime.now().millisecondsSinceEpoch}',
        },
      };
    }

    if (method == 'POST' && path == '/security/pin/verify') {
      return {
        'success': true,
        'message': 'Verifikasi PIN Sukses (Demo Fallback)',
        'data': {
          'token': 'PIN-TOKEN-DEMO-${DateTime.now().millisecondsSinceEpoch}',
        },
      };
    }

    if (path == '/promos' && method == 'GET') {
      return {
        'success': true,
        'data': [
          {
            'id': 1,
            'code': 'HEMAT5K',
            'name': 'Potongan Langsung Rp 5.000',
            'description': 'Diskon langsung Rp 5.000 untuk transaksi minimal Rp 10.000.',
            'type': 'discount',
            'value_type': 'fixed',
            'value': 500000,
            'value_display': 'Rp 5.000',
            'max_discount': null,
            'max_discount_display': null,
            'min_transaction': 1000000,
            'min_transaction_display': 'Rp 10.000',
            'remaining_quota': 120,
            'per_user_limit': 3,
            'target_category_id': null,
            'target_category_name': null,
            'starts_at': DateTime.now().subtract(const Duration(days: 5)).toIso8601String(),
            'ends_at': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
          },
          {
            'id': 2,
            'code': 'CASHBACK10',
            'name': 'Cashback Saldo 10%',
            'description': 'Dapatkan cashback 10% hingga Rp 15.000 ke saldo FillBill.',
            'type': 'cashback',
            'value_type': 'percentage',
            'value': 1000,
            'value_display': '10%',
            'max_discount': 1500000,
            'max_discount_display': 'Rp 15.000',
            'min_transaction': 2000000,
            'min_transaction_display': 'Rp 20.000',
            'remaining_quota': 50,
            'per_user_limit': 2,
            'target_category_id': null,
            'target_category_name': null,
            'starts_at': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
            'ends_at': DateTime.now().add(const Duration(days: 15)).toIso8601String(),
          },
        ],
      };
    }

    if (path == '/promos/validate' &&
        method == 'POST' &&
        body is Map<String, dynamic>) {
      final code = (body['promo_code']?.toString() ?? '').trim().toUpperCase();
      final amount = (body['amount'] as num?)?.toInt() ?? 1000000;
      if (code == 'EXPIRED') {
        return {
          'success': false,
          'error_code': 'PROMO_EXPIRED',
          'message': 'Masa berlaku promo ini sudah berakhir.',
        };
      }
      if (code != 'HEMAT5K' && code != 'CASHBACK10') {
        return {
          'success': false,
          'error_code': 'PROMO_NOT_FOUND',
          'message': 'Kode promo tidak ditemukan.',
        };
      }
      final isDiscount = code == 'HEMAT5K';
      if (isDiscount && amount < 1000000) {
        return {
          'success': false,
          'error_code': 'PROMO_MIN_TRANSACTION',
          'message': 'Minimal transaksi Rp 10.000 untuk promo ini.',
        };
      }
      if (!isDiscount && amount < 2000000) {
        return {
          'success': false,
          'error_code': 'PROMO_MIN_TRANSACTION',
          'message': 'Minimal transaksi Rp 20.000 untuk promo ini.',
        };
      }
      final discount = isDiscount ? 500000 : 0;
      final cashback = isDiscount ? 0 : (amount * 0.1).round().clamp(0, 1500000);
      final finalPay = (amount - discount).clamp(0, amount);
      return {
        'success': true,
        'data': {
          'promo': {
            'id': isDiscount ? 1 : 2,
            'code': code,
            'name': isDiscount ? 'Potongan Langsung Rp 5.000' : 'Cashback Saldo 10%',
            'type': isDiscount ? 'discount' : 'cashback',
            'value_type': isDiscount ? 'fixed' : 'percentage',
            'value': isDiscount ? 500000 : 1000,
            'value_display': isDiscount ? 'Rp 5.000' : '10%',
            'min_transaction': isDiscount ? 1000000 : 2000000,
            'min_transaction_display': isDiscount ? 'Rp 10.000' : 'Rp 20.000',
          },
          'original_price': amount,
          'original_price_display': CurrencyFormatter.formatCents(amount),
          'discount': discount,
          'discount_display': CurrencyFormatter.formatCents(discount),
          'cashback': cashback,
          'cashback_display': CurrencyFormatter.formatCents(cashback),
          'final_pay': finalPay,
          'final_pay_display': CurrencyFormatter.formatCents(finalPay),
        },
      };
    }

    if (path == '/transactions' &&
        method == 'POST' &&
        body is Map<String, dynamic>) {
      final amount = body['amount'] as int? ?? 0;
      final sku = body['sku_code']?.toString() ?? '';
      final promoCode = body['promo_code']?.toString();
      final demoFee = switch (sku) {
        'PLNPOST' || 'PDAM_KOTA' || 'BPJSKES' => 250000,
        'DNAPOPEN' || 'GOPAYOPEN' || 'OVOOPEN' || 'SPAYOPEN' || 'LINKAJAOPEN' => 100000,
        _ => 0,
      };
      final baseSellPrice = amount + demoFee;
      final discount = promoCode?.toUpperCase() == 'HEMAT5K' ? 500000 : 0;
      final cashback = promoCode?.toUpperCase() == 'CASHBACK10'
          ? (baseSellPrice * 0.1).round().clamp(0, 1500000)
          : 0;
      final sellPrice = (baseSellPrice - discount).clamp(0, baseSellPrice);
      return {
        'success': true,
        'message': 'Transaksi Berhasil Diproses',
        'data': {
          'id': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          'sku_code': body['sku_code'],
          'product_name': body['sku_code'],
          'customer_number': body['customer_number'],
          'amount_cents': amount,
          'amount_display': CurrencyFormatter.formatCents(amount),
          'sell_price_cents': sellPrice,
          'sell_price_display': CurrencyFormatter.formatCents(sellPrice),
          if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode.toUpperCase(),
          'discount': discount,
          'discount_display': CurrencyFormatter.formatCents(discount),
          'cashback': cashback,
          'cashback_display': CurrencyFormatter.formatCents(cashback),
          'status': 'success',
          if (RegExp(r'^PLN[-_]?(?:TOKEN|PRE|[0-9])').hasMatch(sku))
            'serial_number': '1234-5678-9012-3456-7890',
          'provider_ref':
              'SN-0041${DateTime.now().millisecondsSinceEpoch % 1000000000}',
          'created_at': DateTime.now().toIso8601String(),
        },
      };
    }
    if (method == 'GET' && path == '/home') {
      return {
        'success': true,
        'message': 'Mock Home Data (Offline Mode)',
        'data': {
          'user': {
            'id': 1,
            'name': 'Budi Santoso',
            'phone': '+6281234567890',
            'email': 'budi@example.com',
            'tier': {'name': 'end_user', 'label': 'End User'},
            'is_verified': true,
          },
          'wallet': {
            'balance_cents': 25000000,
            'balance_display': 'Rp 250.000,00',
            'currency': 'IDR',
          },
          'categories': [
            {'id': 1, 'name': 'Pulsa', 'code': 'pulsa', 'icon_url': null},
            {
              'id': 2,
              'name': 'Paket Data',
              'code': 'paket_data',
              'icon_url': null,
            },
            {
              'id': 3,
              'name': 'Token Listrik',
              'code': 'token_listrik',
              'icon_url': null,
            },
            {
              'id': 4,
              'name': 'Tagihan Listrik',
              'code': 'tagihan_listrik',
              'icon_url': null,
            },
            {'id': 5, 'name': 'E-Wallet', 'code': 'emoney', 'icon_url': null},
            {'id': 6, 'name': 'PDAM Air', 'code': 'pdam', 'icon_url': null},
          ],
          'recent_transactions': [
            {
              'id': 101,
              'sku_code': 'TLS-10000',
              'product_name': 'Telkomsel 10.000',
              'customer_number': '081234567890',
              'amount_cents': 1000000,
              'amount_display': 'Rp 10.000,00',
              'sell_price_cents': 1100000,
              'sell_price_display': 'Rp 11.000,00',
              'status': 'success',
              'provider_ref': 'SN-20261109-99124',
              'created_at': DateTime.now()
                  .subtract(const Duration(hours: 2))
                  .toIso8601String(),
            },
          ],
        },
      };
    }

    if (method == 'GET' && path == '/products/operator-prefix') {
      return {
        'success': true,
        'data': [
          {
            'id': 1,
            'sku_code': 'TLS-5000',
            'name': 'Telkomsel 5.000',
            'description': 'Masa aktif 7 hari',
            'product_type': 'prepaid',
            'sell_price': 585000,
            'sell_price_display': 'Rp 5.850,00',
            'provider': 'Telkomsel',
            'is_active': true,
          },
          {
            'id': 2,
            'sku_code': 'TLS-10000',
            'name': 'Telkomsel 10.000',
            'description': 'Masa aktif 15 hari',
            'product_type': 'prepaid',
            'sell_price': 1085000,
            'sell_price_display': 'Rp 10.850,00',
            'provider': 'Telkomsel',
            'is_active': true,
          },
        ],
      };
    }

    if (method == 'GET' && path == '/wallet/channels') {
      return {
        'success': true,
        'data': [
          {
            'group': 'Virtual Account',
            'items': [
              {
                'code': 'bca_va',
                'name': 'BCA Virtual Account',
                'fee_display': 'Rp 2.500',
                'fee_type': 'flat',
                'is_active': true,
              },
              {
                'code': 'mandiri_va',
                'name': 'Mandiri Virtual Account',
                'fee_display': 'Rp 2.500',
                'fee_type': 'flat',
                'is_active': true,
              },
            ],
          },
          {
            'group': 'Instant QRIS',
            'items': [
              {
                'code': 'qris',
                'name': 'QRIS All Payment',
                'fee_display': '0.7%',
                'fee_type': 'percentage',
                'is_active': true,
              },
            ],
          },
        ],
      };
    }

    if (method == 'GET' && path == '/wallet/mutations') {
      return {
        'success': true,
        'data': [
          {
            'id': 1,
            'type': 'credit',
            'amount_cents': 50000000,
            'amount_display': 'Rp 500.000,00',
            'description': 'Top Up Saldo via BCA VA',
            'reference': 'TOPUP-20261109-01',
            'balance_after_cents': 50000000,
            'created_at': DateTime.now()
                .subtract(const Duration(days: 1))
                .toIso8601String(),
          },
          {
            'id': 2,
            'type': 'debit',
            'amount_cents': 1085000,
            'amount_display': 'Rp 10.850,00',
            'description': 'Pembelian Telkomsel 10.000',
            'reference': 'TRX-20261109-99',
            'balance_after_cents': 48915000,
            'created_at': DateTime.now()
                .subtract(const Duration(hours: 3))
                .toIso8601String(),
          },
        ],
      };
    }

    if (path == '/wallet' && method == 'GET') {
      return {
        'success': true,
        'data': {
          'balance_cents': 25000000,
          'balance_display': 'Rp 250.000,00',
          'currency': 'IDR',
        },
      };
    }

    if (method == 'GET' && path == '/products') {
      return {
        'success': true,
        'data': [
          {
            'id': 101,
            'sku_code': 'DANA20',
            'name': 'DANA Rp 20.000',
            'category': 'emoney',
            'brand': 'DANA',
            'sell_price_cents': 2000000,
            'sell_price_display': 'Rp 20.000',
            'admin_fee': 1000,
            'admin_fee_display': 'Rp 1.000',
            'is_active': true,
          },
          {
            'id': 102,
            'sku_code': 'DANA50',
            'name': 'DANA Rp 50.000',
            'category': 'emoney',
            'brand': 'DANA',
            'sell_price_cents': 5000000,
            'sell_price_display': 'Rp 50.000',
            'admin_fee': 1000,
            'admin_fee_display': 'Rp 1.000',
            'is_active': true,
          },
          {
            'id': 103,
            'sku_code': 'DANA100',
            'name': 'DANA Rp 100.000',
            'category': 'emoney',
            'brand': 'DANA',
            'sell_price_cents': 10000000,
            'sell_price_display': 'Rp 100.000',
            'admin_fee': 1000,
            'admin_fee_display': 'Rp 1.000',
            'is_active': true,
          },
        ],
      };
    }

    return null;
  }
}
