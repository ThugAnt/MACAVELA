import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/async_view.dart';
import '../../core/ui_kit.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';
import '../archive/receipt_tile.dart';

/// Balans kartındakı bölmələr üçün filtr.
enum TransactionFilter { pending, paid, cancelled, total }

List<GuideTransaction> applyTransactionFilter(
  List<GuideTransaction> items,
  TransactionFilter filter,
) {
  return switch (filter) {
    TransactionFilter.pending =>
      items.where((t) => t.status == 'pending').toList(),
    TransactionFilter.paid => items.where((t) => t.status == 'paid').toList(),
    TransactionFilter.cancelled => items
        .where((t) => t.status == 'rejected' || t.status == 'reversed')
        .toList(),
    TransactionFilter.total => items.toList(),
  };
}

/// Gözlənilən, ödənilmiş, ləğv edilmiş və ümumi əməliyyatlar siyahısı.
class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({
    super.key,
    required this.title,
    required this.filter,
  });

  final String title;
  final TransactionFilter filter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AppBackground(
        child: AsyncView<List<GuideTransaction>>(
          load: () async {
            final all = await Repository.transactions();
            final filtered = applyTransactionFilter(all, filter)
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return filtered;
          },
          loading: const AppSkeletonList(count: 6),
          builder: (context, items) {
            if (items.isEmpty) {
              return AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: context.tr('balance.empty'),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              itemCount: items.length,
              itemBuilder: (context, i) =>
                  ReceiptListTile(transaction: items[i]),
            );
          },
        ),
      ),
    );
  }
}
