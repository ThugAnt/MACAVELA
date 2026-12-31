import 'package:flutter/material.dart';

import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Maliyyə: bələdçi balansları, çıxarış sorğuları, ödəniş tarixçəsi.
class AdminFinanceScreen extends StatefulWidget {
  const AdminFinanceScreen({super.key});

  @override
  State<AdminFinanceScreen> createState() => _AdminFinanceScreenState();
}

class _AdminFinanceScreenState extends State<AdminFinanceScreen> {
  late Future<List<AdminPayout>> _payouts = AdminOpsApi.payouts();
  late Future<List<GuideBalanceRow>> _balances = AdminOpsApi.guideBalances();
  bool _busy = false;

  void _reload() {
    setState(() {
      _payouts = AdminOpsApi.payouts();
      _balances = AdminOpsApi.guideBalances();
    });
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _decide(AdminPayout p, String status) async {
    String? ref;
    if (status == 'paid') {
      final c = TextEditingController(text: p.providerRef);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Çıxarışı ödənilmiş et'),
          content: TextField(
            controller: c,
            decoration: const InputDecoration(
              labelText: 'Bank / ödəniş istinadı (məcburi deyil)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ləğv et')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Ödənildi')),
          ],
        ),
      );
      if (ok != true) return;
      ref = c.text.trim();
    }
    if (status == 'rejected') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Çıxarışı rədd et'),
          content: Text(
              '${p.guideName.isEmpty ? 'Bələdçi' : p.guideName} · ${p.amount.toStringAsFixed(2)} AZN sorğusu rədd edilsin?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ləğv et')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Rədd et')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    try {
      final result = await AdminOpsApi.decidePayout(p.id, status, providerRef: ref);
      _snack(result == 'unchanged' ? 'Dəyişiklik yoxdur.' : 'Əməliyyat yadda saxlanıldı.');
      _reload();
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Maliyyə'),
          actions: [
            IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Çıxarış sorğuları'),
              Tab(text: 'Bələdçi balansları'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: TabBarView(
                children: [
                  FutureBuilder<List<AdminPayout>>(
                    future: _payouts,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final list = snap.data ?? const <AdminPayout>[];
                      if (list.isEmpty) {
                        return const Center(
                            child: Text('Çıxarış sorğusu yoxdur.'));
                      }
                      final totalPaid = list
                          .where((p) => p.status == 'paid')
                          .fold<double>(0, (s, p) => s + p.amount);
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                        children: [
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.summarize_outlined),
                              title: Text(
                                  'Ödənilmiş cəmi: ${totalPaid.toStringAsFixed(2)} AZN'),
                              subtitle: Text(
                                  'Sorğu sayı: ${list.length} · Gözləyən: ${list.where((p) => !p.finalStatus).length}'),
                            ),
                          ),
                          for (final p in list)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${p.guideName.isEmpty ? 'Bələdçi' : p.guideName} · ${p.amount.toStringAsFixed(2)} ${p.currency}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        Chip(
                                          label: Text(p.statusLabel,
                                              style: const TextStyle(fontSize: 11)),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    Text(
                                      'Sorğu: ${dateText(p.createdAt)}'
                                      '${p.processedAt == null ? '' : ' · Yekun: ${dateText(p.processedAt)}'}'
                                      '${p.providerRef.isEmpty ? '' : ' · İstinad: ${p.providerRef}'}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (!p.finalStatus)
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          if (p.requested)
                                            TextButton(
                                              onPressed: () =>
                                                  _decide(p, 'processing'),
                                              child: const Text('Emala al'),
                                            ),
                                          TextButton(
                                            onPressed: () => _decide(p, 'rejected'),
                                            style: TextButton.styleFrom(
                                              foregroundColor: Theme.of(context)
                                                  .colorScheme
                                                  .error,
                                            ),
                                            child: const Text('Rədd et'),
                                          ),
                                          FilledButton(
                                            onPressed: () => _decide(p, 'paid'),
                                            child: const Text('Ödənildi'),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  FutureBuilder<List<GuideBalanceRow>>(
                    future: _balances,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final list = snap.data ?? const <GuideBalanceRow>[];
                      if (list.isEmpty) {
                        return const Center(child: Text('Bələdçi yoxdur.'));
                      }
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                        children: [
                          for (final b in list)
                            Card(
                              child: ListTile(
                                title: Text(b.name.isEmpty ? 'Bələdçi' : b.name),
                                subtitle: Text(
                                  'Qazanılmış: ${b.earned.toStringAsFixed(2)} AZN · '
                                  'Çıxarılan/gözləyən: ${b.reserved.toStringAsFixed(2)} AZN',
                                ),
                                trailing: Text(
                                  '${b.available.toStringAsFixed(2)} AZN',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
