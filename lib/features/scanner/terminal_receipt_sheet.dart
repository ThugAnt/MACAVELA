import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import 'terminal_purchase.dart';

/// Kart oxunduqdan sonra yalnız həmin alışın məlumatını göstərir.
Future<void> showTerminalReceiptSheet(
  BuildContext context,
  TerminalPurchase purchase,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _TerminalReceiptSheet(purchase: purchase),
  );
}

class _TerminalReceiptSheet extends StatelessWidget {
  const _TerminalReceiptSheet({required this.purchase});

  final TerminalPurchase purchase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.point_of_sale, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('scanner.purchaseTitle'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  context.tr('scanner.demoBadge'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Row(
            label: context.tr('scanner.store'),
            value: purchase.storeName,
          ),
          _Row(
            label: context.tr('scanner.amount'),
            value: purchase.gross.toString(),
            bold: true,
          ),
          _Row(
            label: context.tr('scanner.commission'),
            value:
                '${purchase.commission} (${purchase.commissionText})',
          ),
          _Row(
            label: context.tr('scanner.bonus'),
            value: purchase.bonus.toString(),
          ),
          _Row(
            label: context.tr('scanner.card'),
            value: purchase.maskedCard,
          ),
          _Row(
            label: context.tr('scanner.time'),
            value: formatDateTime(purchase.at),
          ),
          const Divider(height: 24),
          Text(
            context.tr('scanner.demoNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('scanner.close')),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
