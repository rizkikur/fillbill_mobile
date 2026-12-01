import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../products/presentation/product_notifier.dart';
import '../domain/wallet_entity.dart';
import 'snap_webview_screen.dart';
import 'wallet_notifier.dart';
import '../data/topup_recovery_store.dart';

Future<bool> runLiveTopup(
  BuildContext context,
  WidgetRef ref, {
  bool resumePending = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final wallet = ref.read(walletNotifierProvider.notifier);
  if (!wallet.beginTopupFlow()) return false;

  bool isCurrent() =>
      context.mounted && ref.read(walletNotifierProvider.notifier) == wallet;

  try {
    final created = resumePending
        ? await wallet.resumePendingTopup()
        : await wallet.proceedTopup();
    ref.invalidate(pendingTopupProvider);
    if (!isCurrent()) return false;
    if (created == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ref.read(walletNotifierProvider).errorMessage ??
                'Top-up belum dapat dimulai.',
          ),
        ),
      );
      return false;
    }

    TopupResultEntity? status =
        created.isTerminal ? created : await wallet.getTopupStatus(created.id);
    if (!isCurrent()) return false;

    final url = Uri.tryParse(status?.paymentUrl ?? '');
    if (status?.status == 'pending' &&
        url != null &&
        url.scheme == 'https' &&
        url.host.isNotEmpty) {
      await navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => SnapWebviewScreen(paymentUrl: url.toString()),
        ),
      );
      for (final seconds in [0, 1, 2, 3]) {
        if (seconds > 0) await Future<void>.delayed(Duration(seconds: seconds));
        if (!isCurrent()) return false;
        status = await wallet.getTopupStatus(created.id);
        if (status?.isTerminal == true) break;
      }
    }

    if (!isCurrent()) return false;
    final paid = status?.isPaid == true;
    if (paid) {
      await Future.wait([
        ref.read(homeNotifierProvider.notifier).fetchDashboard(),
        wallet.fetchMutations(),
      ]);
      if (!isCurrent()) return false;
    }

    final message = switch (status?.status) {
      'paid' => 'Pembayaran terkonfirmasi. Saldo dompet Anda telah bertambah.',
      'expired' => 'Permintaan top-up telah kedaluwarsa.',
      'failed' => 'Pembayaran top-up gagal.',
      _ =>
        'Pembayaran belum terkonfirmasi. Gunakan nominal dan metode yang sama untuk mengecek top-up ini.',
    };
    messenger.showSnackBar(SnackBar(content: Text(message)));
    ref.invalidate(pendingTopupProvider);
    return paid;
  } finally {
    wallet.endTopupFlow();
  }
}
