import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../models/guide_transaction.dart';
import 'receipt_detail_screen.dart';

/// Çeklər siyahısında bir əməliyyat. Toxunduqda ətraflı məlumat açılır.
class ReceiptListTile extends StatelessWidget {
  const ReceiptListTile({super.key, required this.transaction});

  final GuideTransaction transaction;

  Color _statusColor(String status) => switch (status) {
        'paid' => LuxuryColors.success,
        'rejected' || 'reversed' => LuxuryColors.danger,
        'approved' => LuxuryColors.gold,
        _ => LuxuryColors.warning,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = transaction;
    final color = _statusColor(t.status);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptDetailScreen(transaction: t),
          ),
        );
      },
      splashColor: const Color(0x1FE3BD6F),
      highlightColor: const Color(0x0FE3BD6F),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.22)),
              ),
              child: Icon(Icons.receipt_long_outlined, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.businessName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          formatDateTime(t.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          context.tr(t.statusKey),
                          style: TextStyle(
                            color: color,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  t.commission?.toString() ?? '—',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: t.commission == null
                        ? LuxuryColors.muted
                        : LuxuryColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${context.tr('receipt.total')}: ${t.grossAmount}',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
