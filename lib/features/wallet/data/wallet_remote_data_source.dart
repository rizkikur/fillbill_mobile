import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/wallet_entity.dart';

abstract class WalletRemoteDataSource {
  Future<ApiResponse<Map<String, dynamic>>> getWalletBalance();
  Future<ApiResponse<List<TopupGroupEntity>>> getTopupChannels();
  Future<ApiResponse<TopupResultEntity>> requestTopup({
    required int amountCents,
    String method = 'payment_gateway',
    String paymentGateway = 'midtrans',
    required String idempotencyKey,
  });
  Future<TopupResultEntity> getTopupStatus(int id);
  Future<ApiResponse<List<WalletMutationEntity>>> getMutations({String? type, int page = 1});
}

class WalletRemoteDataSourceImpl implements WalletRemoteDataSource {
  final DioClient _client;

  WalletRemoteDataSourceImpl(this._client);

  @override
  Future<ApiResponse<Map<String, dynamic>>> getWalletBalance() async {
    final res = await _client.get(ApiEndpoints.wallet);
    return ApiResponse.fromJson(
      res.data,
      (json) => json as Map<String, dynamic>,
    );
  }

  @override
  Future<ApiResponse<List<TopupGroupEntity>>> getTopupChannels() async {
    final res = await _client.get(ApiEndpoints.walletChannels);
    return ApiResponse.fromJson(
      res.data,
      (json) => (json as List).map((e) => TopupGroupEntity.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  @override
  Future<ApiResponse<TopupResultEntity>> requestTopup({
    required int amountCents,
    String method = 'payment_gateway',
    String paymentGateway = 'midtrans',
    required String idempotencyKey,
  }) async {
    final res = await _client.post(
      ApiEndpoints.walletTopup,
      data: {
        'amount': amountCents,
        'method': method,
        'payment_gateway': paymentGateway,
      },
      options: Options(
        validateStatus: (status) => status != null &&
            ((status >= 200 && status < 300) || status == 409),
        headers: {
          'Idempotency-Key': idempotencyKey,
        },
      ),
    );

    final response = res.data as Map<String, dynamic>;
    if (res.statusCode == 409) {
      final original = response['data'];
      if (response['error_code'] == 'IDEMPOTENCY_CONFLICT' &&
          original is Map<String, dynamic> &&
          original['data'] is Map<String, dynamic>) {
        return ApiResponse.fromJson(
          original,
          (json) => TopupResultEntity.fromJson(json as Map<String, dynamic>),
        );
      }
      throw AppException.fromResponse(response, 409);
    }

    return ApiResponse.fromJson(
      response,
      (json) => TopupResultEntity.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  Future<TopupResultEntity> getTopupStatus(int id) async {
    final response = await _client.get(ApiEndpoints.walletTopupDetail(id));
    final result = ApiResponse<TopupResultEntity>.fromJson(
      response.data,
      (json) => TopupResultEntity.fromJson(json as Map<String, dynamic>),
    );
    final topup = result.data;
    if (!result.success || topup == null || topup.id != id) {
      throw const AppException(message: 'Status top-up belum dapat dikonfirmasi.');
    }
    return topup;
  }

  @override
  Future<ApiResponse<List<WalletMutationEntity>>> getMutations({String? type, int page = 1}) async {
    final Map<String, dynamic> query = {'page': page};
    if (type != null && type.isNotEmpty && type != 'all') {
      query['type'] = type;
    }

    final res = await _client.get(
      ApiEndpoints.walletMutations,
      queryParameters: query,
    );

    return ApiResponse.fromJson(
      res.data,
      (json) => (json as List).map((e) => WalletMutationEntity.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

