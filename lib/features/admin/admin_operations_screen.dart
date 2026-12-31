import 'package:flutter/material.dart';

import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Bütün əməliyyatlar: axtarış, status filtri, təsdiq/rədd.
class AdminOperationsScreen extends StatefulWidget {
  const AdminOperationsScreen({super.key});

  @override
  State<AdminOperationsScreen> createState() => _AdminOperationsScreenState();
}

class _AdminOperationsScreenState extends State<AdminOperationsScreen> {
  late Future<List<AdminTxn>> _future = AdminOpsApi.transactions();
  final _search = TextEditingController();
  String _status = '';
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() => _future =
        AdminOpsApi.transactions(status: _status, search: _search.text));
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _approve(AdminTxn t) async {
    final c = TextEditingController(
        text: (t.eligible ?? t.gross).toStringAsFixed(2));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Əməliyyatı təsdiqlə'),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Komissiya hesablanacaq məbləğ (AZN)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ləğv et')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Təsdiqlə')),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _snack('Məbləğ düzgün deyil.');
      return;
    }
    await _run(() => AdminOpsApi.approveTransaction(t.id, amount),
        'Əməliyyat təsdiqləndi.');
  }

  Future<void> _reject(AdminTxn t) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Əməliyyatı rədd et'),
        content: TextField(
          controller: c,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Rədd səbəbi',
            border: OutlineInputBorder(),
          ),
        ),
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
    final reason = c.text.trim();
    if (reason.isEmpty) {
      _snack('Rədd səbəbi məcburidir.');
      return;
    }
    await _run(
        () => AdminOpsApi.rejectTransaction(t.id, reason),
        'Əməliyyat rədd edildi.');
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      _snack(done);
      _reload();
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _statusChip(String s, String label) {
    final selected = _status == s;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _status = selected ? '' : s);
          _reload();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Əməliyyatlar'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _reload(),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Bələdçi, obyekt, çek və ya ID üzrə axtar',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _search.clear();
                    _reload();
                  },
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _statusChip('', 'Hamısı'),
                _statusChip('pending', 'Gözləyir'),
                _statusChip('approved', 'Təsdiq'),
                _statusChip('rejected', 'Rədd'),
                _statusChip('paid', 'Ödənilib'),
                _statusChip('disputed', 'Mübahisəli'),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AdminTxn>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text(Api.errorText(snap.error!)));
                }
                final list = snap.data ?? const <AdminTxn>[];
                if (list.isEmpty) {
                  return const Center(child: Text('Əməliyyat tapılmadı.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final t = list[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${t.businessName} · ${t.gross.toStringAsFixed(2)} AZN',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Chip(
                                  label: Text(t.statusLabel,
                                      style: const TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Bələdçi: ${t.guideName.isEmpty ? '—' : t.guideName}'
                              '${t.guideCode.isEmpty ? '' : ' (${t.guideCode})'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              'Çek: ${t.receiptRef.isEmpty ? '—' : t.receiptRef} · '
                              'Tarix: ${dateText(t.createdAt)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (t.commission != null)
                              Text(
                                'Komissiya: ${t.commission!.toStringAsFixed(2)} AZN',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (t.rejectReason.isNotEmpty)
                              Text(
                                'Səbəb: ${t.rejectReason}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (t.pending)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () => _reject(t),
                                    style: TextButton.styleFrom(
                                      foregroundColor:
                                          Theme.of(context).colorScheme.error,
                                    ),
                                    child: const Text('Rədd et'),
                                  ),
                                  FilledButton(
                                    onPressed: () => _approve(t),
                                    child: const Text('Təsdiqlə'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
