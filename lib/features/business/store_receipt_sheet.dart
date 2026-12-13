import 'package:flutter/material.dart';

import '../../models/sb_models.dart';

/// Mağaza sahibinə tam çeki göstərir: bələdçi, turist, kart və məhsullar.
Future<void> showStoreReceiptSheet(BuildContext context, Txn txn) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StoreReceiptSheet(txn: txn),
  );
}

class _StoreReceiptSheet extends StatelessWidget {
  const _StoreReceiptSheet({required this.txn});

  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final guide = txn.guideName.isEmpty ? 'Bələdçi' : txn.guideName;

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
              Icon(Icons.receipt_long, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      txn.businessName,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      txn.statusLabel,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Text(
                moneyText(txn.eligible ?? txn.gross),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _row(context, 'Bələdçi', guide),
          if (txn.guideCode.isNotEmpty)
            _row(context, 'Bələdçi kodu', txn.guideCode),
          _row(context, 'Çek nömrəsi', txn.id.toUpperCase()),
          if (txn.createdAt != null)
            _row(context, 'Tarix', dateText(txn.createdAt)),
          if (txn.touristName.isNotEmpty)
            _row(context, 'Turist', txn.touristName),
          if (txn.cardLast8.isNotEmpty)
            _row(context, 'Kart', txn.maskedCard),
          if (txn.receiptRef.isNotEmpty)
            _row(context, 'Qəbz', txn.receiptRef),
          if (txn.rejectReason.isNotEmpty)
            _row(context, 'Rədd səbəbi', txn.rejectReason),
          const Divider(height: 24),
          Text(
            'Çekdəki məhsullar',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (txn.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Bu çekdə məhsul qeyd olunmayıb.'),
            )
          else
            for (final item in txn.items) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${item.quantity} × ${moneyText(item.unitPrice)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      moneyText(item.total),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
          const SizedBox(height: 10),
          _row(context, 'Ümumi məbləğ', moneyText(txn.gross), bold: true),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Bağla'),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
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
