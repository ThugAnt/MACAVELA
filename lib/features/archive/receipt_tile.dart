import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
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
    final p = AppPalette.of(context);
    final t = transaction;
    final color = statusColor(context, t.status);

    return GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(14),
      radius: AppRadius.lg,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptDetailScreen(transaction: t),
          ),
        );
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          AppIconBadge(
            icon: Icons.receipt_long_rounded,
            color: color,
            size: 44,
            iconSize: 21,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.businessName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    StatusPill(
                      label: context.tr(t.statusKey),
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formatDateTime(t.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: p.textMuted,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                t.commission?.toString() ?? '—',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                '${context.tr('receipt.total')}: ${t.grossAmount}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: p.textMuted,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
