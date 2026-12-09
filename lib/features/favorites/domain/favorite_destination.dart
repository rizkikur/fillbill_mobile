import 'favorite_service.dart';

class FavoriteDestination {
  const FavoriteDestination({
    required this.id,
    required this.customerNumber,
    this.providerCode,
    this.label,
    this.service,
  });

  final int id;
  final String customerNumber;
  final String? providerCode;
  final String? label;
  final FavoriteService? service;

  factory FavoriteDestination.fromJson(Map<String, dynamic> json) {
    return FavoriteDestination(
      id: json['id'] as int,
      customerNumber: json['customer_number'] as String,
      providerCode: json['provider_code'] as String?,
      label: json['label'] as String?,
      service: FavoriteService.fromCode(json['service'] as String?),
    );
  }
}
