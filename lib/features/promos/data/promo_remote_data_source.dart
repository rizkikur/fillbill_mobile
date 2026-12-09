import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/promo_entity.dart';

abstract class PromoRemoteDataSource {
  Future<ApiResponse<List<PromoEntity>>> getPromos({
    String? type,
    int? categoryId,
  });

  Future<ApiResponse<PromoValidationResult>> validatePromo({
    required String promoCode,
    required String skuCode,
    int? amount,
  });
}

class PromoRemoteDataSourceImpl implements PromoRemoteDataSource {
  final DioClient _client;

  PromoRemoteDataSourceImpl(this._client);

  @override
  Future<ApiResponse<List<PromoEntity>>> getPromos({
    String? type,
    int? categoryId,
  }) async {
    final Map<String, dynamic> query = {};
    if (type != null && type.isNotEmpty) {
      query['type'] = type;
    }
    if (categoryId != null) {
      query['category_id'] = categoryId;
    }

    final res = await _client.get(
      ApiEndpoints.promos,
      queryParameters: query.isEmpty ? null : query,
    );

    return ApiResponse.fromJson(
      res.data as Map<String, dynamic>,
      (json) => (json as List)
          .map((e) => PromoEntity.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  @override
  Future<ApiResponse<PromoValidationResult>> validatePromo({
    required String promoCode,
    required String skuCode,
    int? amount,
  }) async {
    final Map<String, dynamic> body = {
      'promo_code': promoCode.trim(),
      'sku_code': skuCode,
    };
    if (amount != null && amount > 0) {
      body['amount'] = amount;
    }

    final res = await _client.post(
      ApiEndpoints.validatePromo,
      data: body,
    );

    return ApiResponse.fromJson(
      res.data as Map<String, dynamic>,
      (json) => PromoValidationResult.fromJson(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }
}
