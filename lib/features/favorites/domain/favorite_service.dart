enum FavoriteService {
  pulsa('pulsa', 'Pulsa', 'Nomor ponsel'),
  data('paket_data', 'Paket Data', 'Nomor ponsel'),
  plnToken('token_listrik', 'PLN Token', 'Nomor meter atau ID pelanggan'),
  plnBill('tagihan_listrik', 'PLN Tagihan', 'ID pelanggan PLN'),
  ewallet('emoney', 'Top Up E-Wallet', 'Nomor tujuan'),
  pdam('pdam', 'PDAM', 'Nomor pelanggan PDAM'),
  bpjs('bpjs', 'BPJS Kesehatan', 'Nomor peserta BPJS'),
  game('game', 'Voucher Game', 'ID tujuan game');

  const FavoriteService(this.code, this.label, this.numberLabel);

  final String code;
  final String label;
  final String numberLabel;

  static FavoriteService? fromCode(String? code) {
    for (final service in values) {
      if (service.code == code) return service;
    }
    return null;
  }

  static FavoriteService? fromTransaction({
    required String? categoryCode,
    required String skuCode,
    required String productName,
  }) {
    final direct = fromCode(categoryCode?.toLowerCase());
    if (direct != null) return direct;

    final combined = '${skuCode.toLowerCase()} ${productName.toLowerCase()}';
    if (combined.contains('pln') && combined.contains('token')) {
      return plnToken;
    }
    if (combined.contains('pln') || combined.contains('listrik')) {
      return plnBill;
    }
    if (combined.contains('pdam')) return pdam;
    if (combined.contains('bpjs')) return bpjs;
    if (ewallet.providers.keys.any(combined.contains)) return ewallet;
    if (game.providers.keys.any(combined.contains) ||
        combined.contains('mobile legends') ||
        combined.contains('free fire') ||
        combined.contains('pubg') ||
        combined.contains('genshin')) {
      return game;
    }
    if (combined.contains('data') ||
        combined.contains('kuota') ||
        combined.contains('gb')) {
      return data;
    }
    if (combined.contains('pulsa') ||
        combined.contains('tsel') ||
        combined.contains('isat') ||
        combined.contains('xl') ||
        combined.contains('tri') ||
        combined.contains('smartfren')) {
      return pulsa;
    }
    return null;
  }

  String? inferProviderCode({
    required String skuCode,
    required String productName,
  }) {
    if (providers.isEmpty) return null;
    final combined = '${skuCode.toLowerCase()} ${productName.toLowerCase()}';
    for (final entry in providers.entries) {
      if (combined.contains(entry.key) ||
          combined.contains(entry.value.toLowerCase())) {
        return entry.key;
      }
    }
    return null;
  }

  Map<String, String> get providers => switch (this) {
    ewallet => const {
      'shopeepay': 'ShopeePay',
      'linkaja': 'LinkAja!',
      'dana': 'DANA',
      'gopay': 'GoPay',
      'ovo': 'OVO',
    },
    game => const {
      'mlbb': 'Mobile Legends',
      'freefire': 'Free Fire',
      'pubgm': 'PUBG Mobile',
      'genshin': 'Genshin Impact',
    },
    _ => const {},
  };

  String cleanNumber(String value) =>
      this == game ? value.trim() : value.replaceAll(RegExp(r'[\s().-]'), '');

  bool isValidNumber(String rawNumber) {
    final number = cleanNumber(rawNumber);
    return switch (this) {
      pulsa || data || ewallet =>
        RegExp(r'^\+?[0-9]{10,64}$').hasMatch(number) && number.length <= 64,
      plnToken || plnBill => RegExp(r'^[0-9]{11,12}$').hasMatch(number),
      pdam || bpjs => RegExp(r'^[0-9]{6,64}$').hasMatch(number),
      game => number.isNotEmpty && number.length <= 64,
    };
  }
}
