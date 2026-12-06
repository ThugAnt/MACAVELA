import 'package:flutter/material.dart';

import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';

class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AsyncView<List<GuideTransaction>>(
        load: Repository.transactions,
        builder: (context, items) {
          if (items.isEmpty) {
            return const Center(child: Text('Hələ əməliyyat yoxdur.'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = items[i];
              return ListTile(
                title: Text(t.businessName),
                subtitle:
                    Text('${formatDateTime(t.createdAt)} • ${t.statusLabel}'),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      t.commission?.toString() ?? '—',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Alış: ${t.grossAmount}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
