import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../topup_payment_flow.dart';
import '../../data/topup_recovery_store.dart';

class PendingTopupBanner extends ConsumerWidget {
  const PendingTopupBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingTopupProvider);
    final intent = pending.valueOrNull;
    if (intent == null) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: const Color(0xFFFFFBEB),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFFDE68A)),
      ),
      child: ListTile(
        leading:
            const Icon(Icons.sync_problem_rounded, color: Color(0xFFB45309)),
        title: const Text('Top-up belum terkonfirmasi'),
        subtitle: Text(
          '${CurrencyFormatter.formatCents(intent.amountCents)} · ${intent.channelName}\nKetuk untuk cek status pembayaran.',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary),
        onTap: () => runLiveTopup(context, ref, resumePending: true),
      ),
    );
  }
}
