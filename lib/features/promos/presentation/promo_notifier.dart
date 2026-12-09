import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/mockup_provider.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/promo_remote_data_source.dart';
import '../data/promo_repository.dart';
import '../domain/promo_entity.dart';

final promoRepositoryProvider = Provider<PromoRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  return PromoRepository(PromoRemoteDataSourceImpl(client));
});

class PromoFilter {
  final String? type;
  final int? categoryId;

  const PromoFilter({this.type, this.categoryId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PromoFilter &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          categoryId == other.categoryId;

  @override
  int get hashCode => Object.hash(type, categoryId);
}

final activePromosProvider =
    FutureProvider.autoDispose.family<List<PromoEntity>, PromoFilter>((ref, filter) async {
  ref.watch(mockupModeProvider);
  ref.keepAlive();
  final repo = ref.watch(promoRepositoryProvider);
  return repo.getPromos(
    type: filter.type,
    categoryId: filter.categoryId,
  );
});

class PromoValidationState {
  final bool isValidating;
  final PromoValidationResult? appliedPromo;
  final String? errorMessage;

  const PromoValidationState({
    this.isValidating = false,
    this.appliedPromo,
    this.errorMessage,
  });

  PromoValidationState copyWith({
    bool? isValidating,
    PromoValidationResult? appliedPromo,
    bool clearPromo = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PromoValidationState(
      isValidating: isValidating ?? this.isValidating,
      appliedPromo: clearPromo ? null : (appliedPromo ?? this.appliedPromo),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final promoValidationProvider =
    StateNotifierProvider.autoDispose<PromoValidationNotifier, PromoValidationState>((ref) {
  final repo = ref.watch(promoRepositoryProvider);
  return PromoValidationNotifier(repo);
});

class PromoValidationNotifier extends StateNotifier<PromoValidationState> {
  final PromoRepository _repo;

  PromoValidationNotifier(this._repo) : super(const PromoValidationState());

  Future<PromoValidationResult?> validate({
    required String promoCode,
    required String skuCode,
    int? amount,
  }) async {
    final trimmed = promoCode.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        isValidating: false,
        errorMessage: 'Masukkan kode promo terlebih dahulu.',
      );
      return null;
    }

    state = state.copyWith(isValidating: true, clearError: true);
    try {
      final result = await _repo.validatePromo(
        promoCode: trimmed,
        skuCode: skuCode,
        amount: amount,
      );
      if (!mounted) return null;
      state = PromoValidationState(
        isValidating: false,
        appliedPromo: result,
      );
      return result;
    } catch (e) {
      if (!mounted) return null;
      state = state.copyWith(
        isValidating: false,
        errorMessage: PromoErrorMapper.toUserMessage(e),
      );
      return null;
    }
  }

  void clear() {
    state = const PromoValidationState();
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }
}
