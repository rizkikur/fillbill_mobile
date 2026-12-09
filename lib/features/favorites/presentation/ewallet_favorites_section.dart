import 'package:flutter/widgets.dart';

import '../domain/favorite_destination.dart';
import '../domain/favorite_service.dart';
import 'favorite_destinations_section.dart';

class EwalletFavoritesSection extends StatelessWidget {
  const EwalletFavoritesSection({
    super.key,
    required this.providers,
    required this.onSelected,
  });

  final Map<String, String> providers;
  final void Function(String providerCode, String customerNumber) onSelected;

  static const _demoFavorites = [
    FavoriteDestination(
      id: 1,
      providerCode: 'gopay',
      customerNumber: '08561234890',
      label: 'GoPay Customer - NUR D...',
    ),
    FavoriteDestination(
      id: 2,
      providerCode: 'shopeepay',
      customerNumber: '893085612399',
      label: 'ShopeePay - nXXXXXXXX...',
    ),
    FavoriteDestination(
      id: 3,
      providerCode: 'shopeepay',
      customerNumber: '893085688123',
      label: 'ShopeePay - Rizki kurnia...',
    ),
    FavoriteDestination(
      id: 4,
      providerCode: 'ovo',
      customerNumber: '085655781290',
      label: 'OVO - Pay OVO 0856...',
    ),
    FavoriteDestination(
      id: 5,
      providerCode: 'gopay',
      customerNumber: '085655700192',
      label: 'GoPay Customer - GP-08...',
    ),
    FavoriteDestination(
      id: 6,
      providerCode: 'dana',
      customerNumber: '081289012345',
      label: 'DANA - Budi Santoso',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return FavoriteDestinationsSection(
      service: FavoriteService.ewallet,
      providerLabels: providers,
      demoFavorites: _demoFavorites,
      onSelected: onSelected,
    );
  }
}
