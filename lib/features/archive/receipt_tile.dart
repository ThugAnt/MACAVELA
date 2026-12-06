import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../models/guide_transaction.dart';
import 'receipt_detail_screen.dart';

/// Çeklər siyahısında bir əməliyyat. Toxunduqda ətraflı məlumat açılır.
class ReceiptListTile extends StatelessWidget {
  const ReceiptListTile({super.key, required this.transaction});

  final GuideTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = transaction;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        child: Icon(Icons.receipt_long, color: scheme.onPrimaryContainer),
      ),
      title: Text(
        t.businessName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${formatDateTime(t.createdAt)} • ${context.tr(t.statusKey)}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            t.commission?.toString() ?? '—',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            '${context.tr('receipt.total')}: ${t.grossAmount}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptDetailScreen(transaction: t),
          ),
        );
      },
    );
  }
}
