import '../domain/promo_entity.dart';
import 'promo_remote_data_source.dart';

class PromoRepository {
  final PromoRemoteDataSource _remoteSource;

  PromoRepository(this._remoteSource);

  Future<List<PromoEntity>> getPromos({
    String? type,
    int? categoryId,
  }) async {
    final res = await _remoteSource.getPromos(
      type: type,
      categoryId: categoryId,
    );
    return res.data ?? [];
  }

  Future<PromoValidationResult> validatePromo({
    required String promoCode,
    required String skuCode,
    int? amount,
  }) async {
    final res = await _remoteSource.validatePromo(
      promoCode: promoCode,
      skuCode: skuCode,
      amount: amount,
    );
    if (res.data == null) {
      throw Exception('Hasil validasi promo tidak valid.');
    }
    return res.data!;
  }
}
