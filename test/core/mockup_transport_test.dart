import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fillbill_mobile/core/config/app_config.dart';
import 'package:fillbill_mobile/core/errors/app_exception.dart';
import 'package:fillbill_mobile/core/network/dio_client.dart';
import 'package:fillbill_mobile/core/security/secure_storage_service.dart';
import 'package:fillbill_mobile/features/auth/presentation/auth_notifier.dart';
import 'package:fillbill_mobile/features/products/data/product_remote_data_source.dart';
import 'package:fillbill_mobile/features/products/data/product_repository.dart';
import 'package:fillbill_mobile/features/products/presentation/product_notifier.dart';
import 'package:fillbill_mobile/features/products/domain/product_entity.dart';
import 'package:fillbill_mobile/features/transactions/data/transaction_remote_data_source.dart';
import 'package:fillbill_mobile/features/transactions/data/transaction_repository.dart';
import 'package:fillbill_mobile/features/transactions/domain/transaction_entity.dart';
import 'package:fillbill_mobile/features/transactions/presentation/receipt_screen.dart';
import 'package:fillbill_mobile/features/transactions/presentation/transaction_notifier.dart';
import 'package:fillbill_mobile/features/wallet/data/wallet_remote_data_source.dart';
import 'package:fillbill_mobile/features/wallet/data/wallet_repository.dart';
import 'package:fillbill_mobile/features/wallet/data/topup_recovery_store.dart';
import 'package:fillbill_mobile/features/wallet/presentation/wallet_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final FutureOr<ResponseBody> Function(RequestOptions)? onFetch;

  _RecordingAdapter({this.onFetch});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (onFetch != null) return await onFetch!(options);
    return ResponseBody.fromString(
      '{"message":"Backend menolak pembayaran"}',
      422,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Storage extends SecureStorageService {
  String? token;
  int reads = 0;
  Completer<String?>? pendingToken;
  final tokenReadStarted = Completer<void>();
  final pendingPayments = <String, String>{};

  @override
  Future<String?> getAuthToken() async {
    reads++;
    if (!tokenReadStarted.isCompleted) tokenReadStarted.complete();
    final pending = pendingToken;
    return pending == null ? token : await pending.future;
  }

  @override
  Future<String?> readPendingPayment(String scope) async =>
      pendingPayments[scope];

  @override
  Future<void> savePendingPayment(String scope, String value) async {
    pendingPayments[scope] = value;
  }

  @override
  Future<void> clearPendingPayment(String scope) async {
    pendingPayments.remove(scope);
  }
}

class _PendingCatalogRepository extends ProductRepository {
  _PendingCatalogRepository(super.remoteSource);

  final responses = <Completer<List<ProductEntity>>>[];

  @override
  Future<List<ProductEntity>> getProductsByOperatorPrefix(
    String phone,
    String operatorName, {
    String? category,
  }) {
    final response = Completer<List<ProductEntity>>();
    responses.add(response);
    return response.future;
  }
}

void main() {
  test(
    'demo stays local and live forwards backend errors after toggling',
    () async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
          enableAutoMockup: true,
        ),
      );
      final adapter = _RecordingAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final storage = _Storage();
      final client = DioClient(dio: dio, storageService: storage);
      addTearDown(dio.close);

      final response = await client.post<Map<String, dynamic>>(
        '/transactions',
        data: {'sku_code': 'SKU-DEMO', 'customer_number': '081234567899'},
      );
      expect(response.data?['data']['sku_code'], 'SKU-DEMO');
      expect(response.data?['data']['status'], 'success');
      await expectLater(
        client.post('/unsupported'),
        throwsA(isA<AppException>()),
      );
      expect(adapter.requests, isEmpty);
      expect(storage.reads, 0);

      AppConfig.setMockupEnabled(false);
      await expectLater(
        client.post('/transactions'),
        throwsA(
          isA<AppException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );
      expect(adapter.requests.single.path, '/transactions');
      expect(adapter.requests.single.headers['Authorization'], isNull);
      expect(adapter.requests.single.headers['Idempotency-Key'], isNotEmpty);

      storage.token = 'live-session';
      await expectLater(
        client.post('/transactions'),
        throwsA(isA<AppException>()),
      );
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer live-session',
      );
    },
  );

  test(
    'a live request waiting for auth is cancelled when mode changes',
    () async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
        ),
      );
      final adapter = _RecordingAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final storage = _Storage()..pendingToken = Completer<String?>();
      final client = DioClient(dio: dio, storageService: storage);
      addTearDown(dio.close);

      final request = client.post('/transactions');
      final rejected = expectLater(
        request,
        throwsA(
          isA<AppException>().having(
            (error) => error.message,
            'message',
            contains('Mode aplikasi berubah'),
          ),
        ),
      );
      await storage.tokenReadStarted.future;
      expect(storage.reads, 1);

      AppConfig.setMockupEnabled(true);
      AppConfig.setMockupEnabled(false);
      storage.pendingToken!.complete('live-session');

      await rejected;
      expect(adapter.requests, isEmpty);
    },
  );

  testWidgets(
    'demo PIN and payment update the prepaid receipt without network',
    (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
          enableAutoMockup: true,
        ),
      );
      final adapter = _RecordingAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final storage = _Storage();
      final client = DioClient(dio: dio, storageService: storage);
      addTearDown(dio.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioClientProvider.overrideWithValue(client),
            secureStorageProvider.overrideWithValue(storage),
          ],
          child: const MaterialApp(
            home: ReceiptScreen(
              transaction: TransactionEntity(
                id: 0,
                skuCode: 'TLS-10000',
                productName: 'Telkomsel 10.000',
                customerNumber: '081234567899',
                status: 'pending',
                amountCents: 1085000,
                amountDisplay: 'Rp. 10.850',
                sellPriceCents: 1085000,
                sellPriceDisplay: 'Rp. 10.850',
              ),
              pinToExecute: '123456',
            ),
          ),
        ),
      );

      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Transaksi Berhasil!'), findsOneWidget);
      expect(adapter.requests, isEmpty);
      expect(storage.reads, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'lost payment response can be retried with the same key and recover the original transaction',
    () async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
        ),
      );
      ResponseBody json(String body, int status) => ResponseBody.fromString(
            body,
            status,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
      var payments = 0;
      final adapter = _RecordingAdapter(
        onFetch: (request) {
          if (request.path == '/security/pin/challenge') {
            return json('{"data":{"challenge_id":"challenge"}}', 200);
          }
          if (request.path == '/security/pin/verify') {
            return json('{"data":{"token":"pin-token"}}', 200);
          }
          if (++payments == 1) {
            throw DioException(
              requestOptions: request,
              type: DioExceptionType.receiveTimeout,
            );
          }
          return json(
            '{"error_code":"IDEMPOTENCY_CONFLICT","data":{"success":true,"data":'
            '{"id":74,"sku_code":"TLS-10000","customer_number":"081234567899","status":"pending"}}}',
            409,
          );
        },
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final storage = _Storage()..token = 'live-session';
      final client = DioClient(dio: dio, storageService: storage);
      final notifier = TransactionExecutionNotifier(
        TransactionRepository(TransactionRemoteDataSourceImpl(client), storage),
      );
      addTearDown(dio.close);
      addTearDown(notifier.dispose);

      Future<TransactionEntity> submit() => notifier.submitPayment(
            skuCode: 'TLS-10000',
            customerNumber: '081234567899',
            pin: '123456',
            idempotencyKey: 'same-payment-key',
          );

      await expectLater(submit(), throwsA(isA<PaymentOutcomeUnknown>()));
      final recovered = await submit();
      expect(recovered.id, 74);
      expect(recovered.status, 'pending');
      final paymentRequests = adapter.requests.where(
        (r) => r.path == '/transactions',
      );
      expect(paymentRequests.map((r) => r.headers['Idempotency-Key']), [
        'same-payment-key',
        'same-payment-key',
      ]);
      expect(paymentRequests.first.data, paymentRequests.last.data);
    },
  );

  testWidgets(
    'prepaid catalog ignores a stale response after the phone changes',
    (tester) async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
        ),
      );
      List<ProductEntity> catalog(String sku) => [
            ProductEntity.fromJson({'id': 1, 'sku_code': sku, 'name': 'Pulsa'}),
          ];
      final client = DioClient(storageService: _Storage());
      final repo = _PendingCatalogRepository(
        ProductRemoteDataSourceImpl(client),
      );
      final notifier = PrepaidNotifier(repo);
      final responses = repo.responses;
      addTearDown(client.rawDio.close);
      addTearDown(notifier.dispose);

      notifier.setPhoneNumber('0812');
      notifier.setPhoneNumber('08123');
      expect(responses, isEmpty);
      await tester.pump(const Duration(milliseconds: 250));
      expect(responses, hasLength(1));

      notifier.setPhoneNumber('0857');
      await tester.pump(const Duration(milliseconds: 250));
      expect(responses, hasLength(2));
      responses[1].complete(catalog('NEW'));
      await tester.pump();
      expect(notifier.state.products.single.skuCode, 'NEW');

      responses[0].complete(catalog('OLD'));
      await tester.pump();
      expect(notifier.state.products.single.skuCode, 'NEW');
    },
  );

  test(
    'live top-up reuses its key and only becomes paid from backend detail',
    () async {
      AppConfig.initialize(
        AppConfig(
          environment: AppEnvironment.dev,
          apiBaseUrl: 'https://backend.invalid/api/v1',
          enableLogging: false,
        ),
      );
      ResponseBody json(String body, int status) => ResponseBody.fromString(
            body,
            status,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
      var posts = 0;
      var status = 'pending';
      const detail = '{"id":83,"amount":5000000,"status":"pending"}';
      final adapter = _RecordingAdapter(
        onFetch: (request) {
          if (request.path == '/wallet/channels') {
            return json(
              '{"success":true,"data":[{"group":"VA","items":[{"code":"bca_va"}]}]}',
              200,
            );
          }
          if (request.path == '/wallet/mutations') {
            return json('{"success":true,"data":[]}', 200);
          }
          if (request.path == '/wallet/topup/83') {
            return json(
              '{"success":true,"data":{"id":83,"status":"$status"}}',
              200,
            );
          }
          expect(request.path, '/wallet/topup');
          if (++posts == 1) {
            throw DioException(
              requestOptions: request,
              type: DioExceptionType.receiveTimeout,
            );
          }
          return json(
            '{"error_code":"IDEMPOTENCY_CONFLICT","data":{"success":true,"data":$detail}}',
            409,
          );
        },
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final storage = _Storage();
      final client = DioClient(dio: dio, storageService: storage);
      final repo = WalletRepository(WalletRemoteDataSourceImpl(client));
      final notifier = WalletNotifier(
        repo,
        TopupRecoveryStore(storage),
        'test-account',
      );
      addTearDown(dio.close);
      addTearDown(notifier.dispose);
      await notifier.stream.firstWhere(
        (state) => state.selectedChannel != null,
      );

      expect(notifier.beginTopupFlow(), isTrue);
      expect(notifier.beginTopupFlow(), isFalse);
      expect(await notifier.proceedTopup(), isNull);
      final recovered = await notifier.proceedTopup();
      expect(recovered?.id, 83);
      expect(recovered?.isPaid, isFalse);
      final initialRequests =
          adapter.requests.where((r) => r.method == 'POST').toList();
      expect(initialRequests, hasLength(2));
      expect(
        initialRequests.first.headers['Idempotency-Key'],
        initialRequests.last.headers['Idempotency-Key'],
      );

      expect((await notifier.proceedTopup())?.isPaid, isFalse);
      expect(posts, 2);
      status = 'paid';
      expect((await notifier.getTopupStatus(83))?.isPaid, isTrue);
      notifier.endTopupFlow();
    },
  );
}
