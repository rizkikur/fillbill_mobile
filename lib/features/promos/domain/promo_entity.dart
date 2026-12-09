import '../../../core/errors/app_exception.dart';

class PromoEntity {
  final int id;
  final String code;
  final String name;
  final String? description;
  final String type; // 'discount' | 'cashback'
  final String valueType; // 'fixed' | 'percentage'
  final int value;
  final String valueDisplay;
  final int? maxDiscount;
  final String? maxDiscountDisplay;
  final int minTransaction;
  final String minTransactionDisplay;
  final int? remainingQuota;
  final int? perUserLimit;
  final int? targetCategoryId;
  final String? targetCategoryName;
  final DateTime? startsAt;
  final DateTime? endsAt;

  const PromoEntity({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.type,
    required this.valueType,
    required this.value,
    required this.valueDisplay,
    this.maxDiscount,
    this.maxDiscountDisplay,
    this.minTransaction = 0,
    this.minTransactionDisplay = 'Rp 0',
    this.remainingQuota,
    this.perUserLimit,
    this.targetCategoryId,
    this.targetCategoryName,
    this.startsAt,
    this.endsAt,
  });

  bool get isCashback => type.toLowerCase() == 'cashback';
  bool get isDiscount => type.toLowerCase() == 'discount';

  factory PromoEntity.fromJson(Map<String, dynamic> json) {
    return PromoEntity(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      type: (json['type']?.toString() ?? 'discount').toLowerCase(),
      valueType: (json['value_type']?.toString() ?? 'fixed').toLowerCase(),
      value: (json['value'] as num?)?.toInt() ?? 0,
      valueDisplay: json['value_display']?.toString() ?? '',
      maxDiscount: (json['max_discount'] as num?)?.toInt(),
      maxDiscountDisplay: json['max_discount_display']?.toString(),
      minTransaction: (json['min_transaction'] as num?)?.toInt() ?? 0,
      minTransactionDisplay: json['min_transaction_display']?.toString() ?? 'Rp 0',
      remainingQuota: (json['remaining_quota'] as num?)?.toInt(),
      perUserLimit: (json['per_user_limit'] as num?)?.toInt(),
      targetCategoryId: (json['target_category_id'] as num?)?.toInt(),
      targetCategoryName: json['target_category_name']?.toString(),
      startsAt: json['starts_at'] != null
          ? DateTime.tryParse(json['starts_at'].toString())
          : null,
      endsAt: json['ends_at'] != null
          ? DateTime.tryParse(json['ends_at'].toString())
          : null,
    );
  }
}

class PromoValidationResult {
  final PromoEntity promo;
  final int originalPrice;
  final String originalPriceDisplay;
  final int discount;
  final String discountDisplay;
  final int cashback;
  final String cashbackDisplay;
  final int finalPay;
  final String finalPayDisplay;

  const PromoValidationResult({
    required this.promo,
    required this.originalPrice,
    required this.originalPriceDisplay,
    required this.discount,
    required this.discountDisplay,
    required this.cashback,
    required this.cashbackDisplay,
    required this.finalPay,
    required this.finalPayDisplay,
  });

  factory PromoValidationResult.fromJson(Map<String, dynamic> json) {
    final promoJson = json['promo'] is Map<String, dynamic>
        ? json['promo'] as Map<String, dynamic>
        : Map<String, dynamic>.from(json['promo'] as Map? ?? {});

    return PromoValidationResult(
      promo: PromoEntity.fromJson(promoJson),
      originalPrice: (json['original_price'] as num?)?.toInt() ?? 0,
      originalPriceDisplay: json['original_price_display']?.toString() ?? 'Rp 0',
      discount: (json['discount'] as num?)?.toInt() ?? 0,
      discountDisplay: json['discount_display']?.toString() ?? 'Rp 0',
      cashback: (json['cashback'] as num?)?.toInt() ?? 0,
      cashbackDisplay: json['cashback_display']?.toString() ?? 'Rp 0',
      finalPay: (json['final_pay'] as num?)?.toInt() ?? 0,
      finalPayDisplay: json['final_pay_display']?.toString() ?? 'Rp 0',
    );
  }
}

class PromoErrorMapper {
  PromoErrorMapper._();

  static const Set<String> promoErrorCodes = {
    'PROMO_NOT_FOUND',
    'PROMO_INACTIVE',
    'PROMO_NOT_STARTED',
    'PROMO_EXPIRED',
    'PROMO_QUOTA_EXCEEDED',
    'PROMO_USER_LIMIT_REACHED',
    'PROMO_BUDGET_EXCEEDED',
    'PROMO_MIN_TRANSACTION',
    'PROMO_TARGET_MISMATCH',
  };

  static bool isPromoErrorCode(String? code) =>
      code != null && promoErrorCodes.contains(code);

  static String toUserMessage(Object error) {
    if (error is AppException) {
      switch (error.code) {
        case 'PROMO_NOT_FOUND':
          return 'Kode promo tidak ditemukan. Periksa kembali ejaan kode promo Anda.';
        case 'PROMO_INACTIVE':
          return 'Promo ini sedang tidak aktif.';
        case 'PROMO_NOT_STARTED':
          return 'Periode promo ini belum dimulai.';
        case 'PROMO_EXPIRED':
          return 'Masa berlaku promo ini sudah berakhir.';
        case 'PROMO_QUOTA_EXCEEDED':
          return 'Kuota promo ini sudah habis.';
        case 'PROMO_USER_LIMIT_REACHED':
          return 'Anda sudah mencapai batas penggunaan promo ini.';
        case 'PROMO_BUDGET_EXCEEDED':
          return 'Anggaran promo ini telah habis.';
        case 'PROMO_MIN_TRANSACTION':
          return error.message.isNotEmpty
              ? error.message
              : 'Nominal transaksi belum memenuhi syarat minimum promo.';
        case 'PROMO_TARGET_MISMATCH':
          return error.message.isNotEmpty
              ? error.message
              : 'Promo ini tidak berlaku untuk produk yang dipilih.';
      }
      if (error.message.isNotEmpty) {
        return error.message;
      }
    }
    return error.toString().replaceAll('Exception: ', '');
  }
}
