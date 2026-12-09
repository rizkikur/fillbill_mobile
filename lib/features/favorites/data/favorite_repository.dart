import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/favorite_destination.dart';

typedef FavoritePage = ({
  List<FavoriteDestination> items,
  int total,
  bool hasMore,
});

class FavoriteRepository {
  const FavoriteRepository(this._client);

  final DioClient _client;

  Future<FavoritePage> loadPage({
    required int page,
    String? service,
    int perPage = 20,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.favorites,
      queryParameters: {'service': ?service, 'page': page, 'per_page': perPage},
    );
    final json = response.data;
    if (json == null || json['success'] != true) {
      throw AppException(
        message: json?['message'] as String? ?? 'Favorit gagal dimuat.',
      );
    }

    final result = ApiResponse<List<FavoriteDestination>>.fromJson(json, (
      data,
    ) {
      return (data as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(FavoriteDestination.fromJson)
          .toList(growable: false);
    });
    final items = result.data ?? const <FavoriteDestination>[];
    return (
      items: items,
      total: result.meta?.total ?? items.length,
      hasMore: page < (result.meta?.lastPage ?? page),
    );
  }

  Future<void> save({
    int? id,
    required String service,
    required String? providerCode,
    required String customerNumber,
    required String? label,
  }) async {
    final data = {
      'service': service,
      'provider_code': providerCode,
      'customer_number': customerNumber,
      'label': label,
    };
    if (id == null) {
      await _client.post<Map<String, dynamic>>(
        ApiEndpoints.favorites,
        data: data,
      );
    } else {
      await _client.patch(ApiEndpoints.favoriteDetail(id), data: data);
    }
  }

  Future<void> delete(int id) =>
      _client.delete(ApiEndpoints.favoriteDetail(id));
}
