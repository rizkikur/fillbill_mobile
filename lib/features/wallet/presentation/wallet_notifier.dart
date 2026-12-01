import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/wallet_remote_data_source.dart';
import '../data/wallet_repository.dart';
import '../data/topup_recovery_store.dart';
import '../domain/wallet_entity.dart';

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  return WalletRepository(WalletRemoteDataSourceImpl(client));
});

class WalletState {
  final bool isLoading;
  final bool isTopupInProgress;
  final int selectedNominalCents;
  final TopupChannelEntity? selectedChannel;
  final List<TopupGroupEntity> channelGroups;
  final List<WalletMutationEntity> mutations;
  final String activeMutationFilter; // 'all', 'credit', 'debit'
  final TopupResultEntity? topupResult;
  final String? errorMessage;

  const WalletState({
    this.isLoading = false,
    this.isTopupInProgress = false,
    this.selectedNominalCents = 5000000, // Rp 50.000 default
    this.selectedChannel,
    this.channelGroups = const [],
    this.mutations = const [],
    this.activeMutationFilter = 'all',
    this.topupResult,
    this.errorMessage,
  });

  WalletState copyWith({
    bool? isLoading,
    bool? isTopupInProgress,
    int? selectedNominalCents,
    TopupChannelEntity? selectedChannel,
    List<TopupGroupEntity>? channelGroups,
    List<WalletMutationEntity>? mutations,
    String? activeMutationFilter,
    TopupResultEntity? topupResult,
    String? errorMessage,
  }) {
    return WalletState(
      isLoading: isLoading ?? this.isLoading,
      isTopupInProgress: isTopupInProgress ?? this.isTopupInProgress,
      selectedNominalCents: selectedNominalCents ?? this.selectedNominalCents,
      selectedChannel: selectedChannel ?? this.selectedChannel,
      channelGroups: channelGroups ?? this.channelGroups,
      mutations: mutations ?? this.mutations,
      activeMutationFilter: activeMutationFilter ?? this.activeMutationFilter,
      topupResult: topupResult,
      errorMessage: errorMessage,
    );
  }
}

final walletNotifierProvider =
    StateNotifierProvider<WalletNotifier, WalletState>((ref) {
  ref.watch(mockupModeProvider);
  final repo = ref.watch(walletRepositoryProvider);
  return WalletNotifier(
    repo,
    ref.watch(topupRecoveryStoreProvider),
    ref.watch(topupRecoveryScopeProvider),
  );
});

class WalletNotifier extends StateNotifier<WalletState> {
  final WalletRepository _repo;
  final TopupRecoveryStore _recoveryStore;
  final String? _recoveryScope;
  bool _creatingTopup = false;

  WalletNotifier(this._repo, this._recoveryStore, this._recoveryScope)
      : super(const WalletState()) {
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    if (!AppConfig.isMockupEnabled) {
      state = state.copyWith(isLoading: true);
    }
    final channels = await _repo.getChannels();
    if (!mounted) return;
    final mutations = await _repo.getMutations();
    if (!mounted) return;

    TopupChannelEntity? defaultChannel;
    if (channels.isNotEmpty && channels.first.items.isNotEmpty) {
      defaultChannel = channels.first.items.first;
    }

    state = state.copyWith(
      isLoading: false,
      channelGroups: channels,
      selectedChannel: defaultChannel,
      mutations: mutations,
    );
  }

  void selectNominal(int cents) {
    state = state.copyWith(selectedNominalCents: cents);
  }

  void selectChannel(TopupChannelEntity channel) {
    state = state.copyWith(selectedChannel: channel);
  }

  Future<void> fetchMutations({String? filter}) async {
    final type = filter ?? state.activeMutationFilter;
    state = state.copyWith(isLoading: true, activeMutationFilter: type);
    final list = await _repo.getMutations(type: type == 'all' ? null : type);
    if (!mounted) return;
    state = state.copyWith(isLoading: false, mutations: list);
  }

  bool beginTopupFlow() {
    if (!mounted || state.isTopupInProgress) return false;
    state = state.copyWith(isTopupInProgress: true);
    return true;
  }

  void endTopupFlow() {
    if (mounted) state = state.copyWith(isTopupInProgress: false);
  }

  Future<TopupResultEntity?> getTopupStatus(int id) async {
    if (!mounted || AppConfig.isMockupEnabled) return null;
    final revision = AppConfig.mockupRevision;
    try {
      final result = await _repo.getTopupStatus(id);
      if (!mounted || revision != AppConfig.mockupRevision) return null;
      if (result.isTerminal) {
        final scope = _recoveryScope;
        if (scope != null) {
          final intent = await _recoveryStore.read(scope);
          if (intent?.topupId == id) {
            await _recoveryStore.clear(scope, intent!.idempotencyKey);
          }
        }
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  Future<TopupResultEntity?> proceedTopup() async {
    final channel = state.selectedChannel;
    if (channel == null || _creatingTopup) return null;

    final amount = state.selectedNominalCents;
    final scope = _recoveryScope;
    final existing = scope == null ? null : await _recoveryStore.read(scope);
    if (!mounted) return null;
    if (existing != null &&
        !existing.matches(
          amount: amount,
          method: channel.method,
          gateway: channel.paymentGateway,
          channelCode: channel.code,
        )) {
      state = state.copyWith(
        errorMessage:
            'Selesaikan atau cek status top-up sebelumnya sebelum membuat top-up baru.',
      );
      return null;
    }
    final intent = existing ??
        PendingTopupIntent(
          idempotencyKey: _repo.generateTopupKey(),
          amountCents: amount,
          method: channel.method,
          paymentGateway: channel.paymentGateway,
          channelCode: channel.code,
          channelName: channel.name,
        );
    if (scope != null && existing == null) {
      await _recoveryStore.save(scope, intent);
    }
    final isNewIntent = existing == null;
    _creatingTopup = true;
    state = state.copyWith(isLoading: true);
    try {
      final res = intent.topupId != null && !AppConfig.isMockupEnabled
          ? await _repo.getTopupStatus(intent.topupId!)
          : await _repo.requestTopup(
              amountCents: amount,
              method: channel.method,
              paymentGateway: channel.paymentGateway,
              channelCode: channel.code,
              channelName: channel.name,
              idempotencyKey: intent.idempotencyKey,
            );
      if (!mounted) return null;
      if (scope != null && !AppConfig.isMockupEnabled) {
        if (res.isTerminal) {
          await _recoveryStore.clear(scope, intent.idempotencyKey);
        } else if (res.id > 0 && intent.topupId != res.id) {
          await _recoveryStore.save(scope, intent.withTopupId(res.id));
        }
      }
      state = state.copyWith(isLoading: false, topupResult: res);
      return res;
    } catch (error) {
      if (!mounted) return null;
      final status = error is AppException ? error.statusCode : null;
      final rejected = status != null &&
          status >= 400 &&
          status < 500 &&
          status != 408 &&
          status != 409;
      if (rejected && isNewIntent && scope != null) {
        await _recoveryStore.clear(scope, intent.idempotencyKey);
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: rejected && error is AppException
            ? error.message
            : 'Top-up belum terkonfirmasi. Coba lagi dengan nominal dan metode yang sama.',
      );
      return null;
    } finally {
      _creatingTopup = false;
    }
  }

  Future<TopupResultEntity?> resumePendingTopup() async {
    final scope = _recoveryScope;
    if (scope == null || _creatingTopup || AppConfig.isMockupEnabled) {
      return null;
    }
    final intent = await _recoveryStore.read(scope);
    if (intent == null || !mounted) return null;
    _creatingTopup = true;
    state = state.copyWith(isLoading: true);
    try {
      final result = intent.topupId == null
          ? await _repo.requestTopup(
              amountCents: intent.amountCents,
              method: intent.method,
              paymentGateway: intent.paymentGateway,
              channelCode: intent.channelCode,
              channelName: intent.channelName,
              idempotencyKey: intent.idempotencyKey,
            )
          : await _repo.getTopupStatus(intent.topupId!);
      if (!mounted) return null;
      if (result.isTerminal) {
        await _recoveryStore.clear(scope, intent.idempotencyKey);
      } else if (result.id > 0 && intent.topupId != result.id) {
        await _recoveryStore.save(scope, intent.withTopupId(result.id));
      }
      state = state.copyWith(isLoading: false, topupResult: result);
      return result;
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage:
              'Top-up masih belum terkonfirmasi. Periksa koneksi lalu coba cek kembali.',
        );
      }
      return null;
    } finally {
      _creatingTopup = false;
    }
  }
}
