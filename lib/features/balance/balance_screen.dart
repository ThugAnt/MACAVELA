import 'package:flutter/material.dart';

import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../data/repository.dart';
import '../../models/guide_balance.dart';

class BalanceScreen extends StatelessWidget {
  const BalanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AsyncView<GuideBalance>(
        load: Repository.balance,
        builder: (context, b) {
          final scheme = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: scheme.primary,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mövcud balans',
                          style: TextStyle(color: scheme.onPrimary)),
                      const SizedBox(height: 8),
                      Text(
                        b.available.toString(),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              color: scheme.onPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _AmountTile(label: 'Gözləmədə olan', amount: b.pending),
              _AmountTile(label: 'Ödənilmiş', amount: b.paid),
              _AmountTile(label: 'Ümumi qazanc', amount: b.totalEarned),
              _AmountTile(label: 'Ləğv edilmiş', amount: b.cancelled),
            ],
          );
        },
      ),
    );
  }
}

class _AmountTile extends StatelessWidget {
  const _AmountTile({required this.label, required this.amount});

  final String label;
  final Money amount;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      trailing: Text(
        amount.toString(),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
