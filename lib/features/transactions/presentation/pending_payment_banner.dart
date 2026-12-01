import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/payment_recovery_store.dart';
import 'receipt_screen.dart';

class PendingPaymentBanner extends ConsumerWidget {
  const PendingPaymentBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(pendingPaymentProvider);
    final pending = result.isLoading ? null : result.asData?.value;
    if (pending == null) return const SizedBox.shrink();

    return Card(
      child: ListTile(
        leading: const Icon(Icons.pending_actions_outlined),
        title: const Text('Pembayaran belum terkonfirmasi'),
        subtitle: Text(pending.preview.productName),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(
          '/receipt',
          extra: ReceiptArgs(
            transaction: pending.preview,
            pendingPayment: pending,
          ),
        ),
      ),
    );
  }
}
