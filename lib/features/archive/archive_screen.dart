import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/async_view.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';
import 'receipt_tile.dart';

/// Çeklər bölməsi: keçmiş əməliyyatlar. Çekə toxunduqda detallar açılır.
class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AsyncView<List<GuideTransaction>>(
        load: Repository.transactions,
        builder: (context, items) {
          final sorted = <GuideTransaction>[...items]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Text(
                  context.tr('receipts.header'),
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  context.tr('receipts.hint'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: sorted.isEmpty
                    ? Center(child: Text(context.tr('receipts.empty')))
                    : ListView.separated(
                        itemCount: sorted.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) =>
                            ReceiptListTile(transaction: sorted[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
