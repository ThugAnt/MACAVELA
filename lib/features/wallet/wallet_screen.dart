import 'package:flutter/material.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Balans, gözləyən məbləğlər və çıxarış sorğusu.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key, required this.onRefreshMe});

  final Future<void> Function() onRefreshMe;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late Future<Balance> _balance = Api.balance();
  late Future<List<Txn>> _txns = Api.guideTransactions();
  String _period = 'all';

  void _reload() {
    setState(() {
      _balance = Api.balance();
      _txns = Api.guideTransactions();
    });
  }

  DateTime? get _from {
    final now = DateTime.now();
    switch (_period) {
      case 'day':
        return DateTime(now.year, now.month, now.day);
      case 'week':
        return now.subtract(const Duration(days: 7));
      case 'month':
        return now.subtract(const Duration(days: 30));
      default:
        return null;
    }
  }

  Future<void> _requestPayout(Balance b) async {
    final text = TextEditingController(text: b.available.toStringAsFixed(2));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıxarış sorğusu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mövcud balans: ${moneyText(b.available)}'),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Məbləğ (AZN)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Real pul köçürməsi aparılmır. Sorğu qeydə alınır.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Göndər'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final amount = double.tryParse(text.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast('Məbləği düzgün yazın.');
      return;
    }
    try {
      await Api.requestPayout(amount);
      _toast('Sorğunuz qəbul edildi.');
      _reload();
    } catch (e) {
      _toast(Api.errorText(e));
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kartım'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<Balance>(
        future: _balance,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _ErrorBox(
                message: Api.errorText(snap.error!), onRetry: _reload);
          }
          final b = snap.data ?? const Balance();
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withValues(alpha: 0.7),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Mövcud balans',
                          style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 8),
                      Text(
                        moneyText(b.available),
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Ümumi qazanc: ${moneyText(b.totalEarned)}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Gözləyən',
                        value: moneyText(b.pendingGross),
                        subtitle: '${b.pendingCount} əməliyyat',
                        icon: Icons.hourglass_empty,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Ödənilmiş',
                        value: moneyText(b.paid),
                        subtitle: 'Tarixçə',
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Sorğu edilib',
                        value: moneyText(b.requested),
                        subtitle: 'Çıxarış',
                        icon: Icons.outbox_outlined,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Ləğv edilmiş',
                        value: moneyText(b.cancelled),
                        subtitle: 'Rədd / geri',
                        icon: Icons.block,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: b.available > 0 ? () => _requestPayout(b) : null,
                    icon: const Icon(Icons.account_balance_outlined),
                    label: const Text('Çıxarış sorğusu'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Text('Son əməliyyatlar',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in const [
                      ['all', 'Hamısı'],
                      ['day', 'Gündəlik'],
                      ['week', 'Həftəlik'],
                      ['month', 'Aylıq'],
                    ])
                      ChoiceChip(
                        label: Text(p[1]),
                        selected: _period == p[0],
                        onSelected: (_) => setState(() => _period = p[0]),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                FutureBuilder<List<Txn>>(
                  future: _txns,
                  builder: (context, s2) {
                    if (s2.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (s2.hasError) {
                      return Text(Api.errorText(s2.error!));
                    }
                    final from = _from;
                    final items = (s2.data ?? const <Txn>[])
                        .where((t) =>
                            from == null ||
                            (t.createdAt?.isAfter(from) ?? false))
                        .toList();
                    if (items.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Bu dövrdə əməliyyat yoxdur.'),
                      );
                    }
                    return Column(
                      children: [for (final t in items.take(8)) _TxnTile(t: t)],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16),
                const SizedBox(width: 6),
                Text(title, style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
            const SizedBox(height: 8),
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  const _TxnTile({required this.t});

  final Txn t;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.receipt_outlined),
      title: Text(t.businessName),
      subtitle: Text('${dateText(t.createdAt)} · ${t.statusLabel}'),
      trailing: Text(moneyText(t.gross)),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Yenidən')),
          ],
        ),
      ),
    );
  }
}
