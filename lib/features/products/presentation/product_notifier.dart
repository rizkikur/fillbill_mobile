import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/mockup_provider.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/operator_detector.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/product_remote_data_source.dart';
import '../data/product_repository.dart';
import '../domain/product_entity.dart';

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  return ProductRepository(ProductRemoteDataSourceImpl(client));
});

// Home Dashboard State & Notifier
class HomeState {
  final bool isLoading;
  final bool isBalanceHidden;
  final HomeDashboardData? data;
  final String? errorMessage;

  const HomeState({
    this.isLoading = false,
    this.isBalanceHidden = false,
    this.data,
    this.errorMessage,
  });

  HomeState copyWith({
    bool? isLoading,
    bool? isBalanceHidden,
    HomeDashboardData? data,
    String? errorMessage,
  }) {
    return HomeState(
      isLoading: isLoading ?? this.isLoading,
      isBalanceHidden: isBalanceHidden ?? this.isBalanceHidden,
      data: data ?? this.data,
      errorMessage: errorMessage,
    );
  }
}

final homeNotifierProvider = StateNotifierProvider<HomeNotifier, HomeState>((ref) {
  ref.watch(mockupModeProvider);
  final repo = ref.watch(productRepositoryProvider);
  return HomeNotifier(repo);
});

class HomeNotifier extends StateNotifier<HomeState> {
  final ProductRepository _repo;

  HomeNotifier(this._repo) : super(const HomeState()) {
    fetchDashboard();
  }

  Future<void> fetchDashboard() async {
    if (!AppConfig.isMockupEnabled) {
      state = state.copyWith(isLoading: true, errorMessage: null);
    }
    try {
      final data = await _repo.getHomeDashboard();
      if (!mounted) return;
      state = state.copyWith(isLoading: false, data: data);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void toggleBalanceVisibility() {
    state = state.copyWith(isBalanceHidden: !state.isBalanceHidden);
  }
}

// Prepaid Transaction State & Notifier
class PrepaidState {
  final String phone;
  final CellularOperatorInfo operatorInfo;
  final String activeTab; // 'pulsa' or 'data'
  final List<ProductEntity> products;
  final ProductEntity? selectedProduct;
  final bool isLoading;

  const PrepaidState({
    this.phone = '',
    this.operatorInfo = const CellularOperatorInfo(
      type: CellularOperatorType.unknown,
      name: 'Nomor Ponsel',
      code: 'unknown',
      primaryColor: Colors.grey,
      icon: Icons.phone_android,
    ),
    this.activeTab = 'pulsa',
    this.products = const [],
    this.selectedProduct,
    this.isLoading = false,
  });

  PrepaidState copyWith({
    String? phone,
    CellularOperatorInfo? operatorInfo,
    String? activeTab,
    List<ProductEntity>? products,
    ProductEntity? selectedProduct,
    bool clearSelection = false,
    bool? isLoading,
  }) {
    return PrepaidState(
      phone: phone ?? this.phone,
      operatorInfo: operatorInfo ?? this.operatorInfo,
      activeTab: activeTab ?? this.activeTab,
      products: products ?? this.products,
      selectedProduct: clearSelection ? null : selectedProduct ?? this.selectedProduct,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final prepaidNotifierProvider = StateNotifierProvider<PrepaidNotifier, PrepaidState>((ref) {
  final repo = ref.watch(productRepositoryProvider);
  return PrepaidNotifier(repo);
});

class PrepaidNotifier extends StateNotifier<PrepaidState> {
  final ProductRepository _repo;

  PrepaidNotifier(this._repo) : super(const PrepaidState());

  Timer? _catalogDebounce;
  int _catalogRevision = 0;

  void setPhoneNumber(String phone) {
    if (phone == state.phone) return;
    _scheduleCatalog(
      phone: phone,
      operatorInfo: OperatorDetector.detect(phone),
      category: state.activeTab,
    );
  }

  void setActiveTab(String tab) {
    if (tab == state.activeTab) return;
    _scheduleCatalog(phone: state.phone, operatorInfo: state.operatorInfo, category: tab);
  }

  void selectProduct(ProductEntity product) {
    state = state.copyWith(selectedProduct: product);
  }

  void reset() {
    _catalogDebounce?.cancel();
    _catalogRevision++;
    state = const PrepaidState();
  }

  void _scheduleCatalog({
    required String phone,
    required CellularOperatorInfo operatorInfo,
    required String category,
  }) {
    _catalogDebounce?.cancel();
    final revision = ++_catalogRevision;
    final canLoad = phone.length >= 4 && operatorInfo.type != CellularOperatorType.unknown;
    state = state.copyWith(
      phone: phone,
      operatorInfo: operatorInfo,
      activeTab: category,
      products: const [],
      clearSelection: true,
      isLoading: canLoad,
    );
    if (!canLoad) return;

    _catalogDebounce = Timer(const Duration(milliseconds: 250), () async {
      final modeRevision = AppConfig.mockupRevision;
      final products = await _repo.getProductsByOperatorPrefix(
        phone,
        operatorInfo.name,
        category: category,
      );
      if (!mounted || revision != _catalogRevision || modeRevision != AppConfig.mockupRevision) {
        return;
      }
      state = state.copyWith(isLoading: false, products: products);
    });
  }

  @override
  void dispose() {
    _catalogDebounce?.cancel();
    super.dispose();
  }
}
