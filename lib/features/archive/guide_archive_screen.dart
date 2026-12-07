import 'package:flutter/material.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Bələdçinin bütün əməliyyatları və komissiya nəticələri.
class GuideArchiveScreen extends StatefulWidget {
  const GuideArchiveScreen({super.key});

  @override
  State<GuideArchiveScreen> createState() => _GuideArchiveScreenState();
}

class _GuideArchiveScreenState extends State<GuideArchiveScreen> {
  late Future<List<Txn>> _future = Api.guideTransactions();
  String _filter = 'all';

  void _reload() => setState(() => _future = Api.guideTransactions());

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return const Color(0xFF2F9E44);
      case 'rejected':
      case 'reversed':
        return const Color(0xFFC92A2A);
      default:
        return const Color(0xFFE8590C);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arxiv'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<Txn>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(Api.errorText(snap.error!),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                        onPressed: _reload, child: const Text('Yenidən')),
                  ],
                ),
              ),
            );
          }
          final all = snap.data ?? const <Txn>[];
          final items =
              _filter == 'all' ? all : all.where((t) => t.status == _filter).toList();

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Row(
                  children: [
                    for (final f in const [
                      ['all', 'Hamısı'],
                      ['pending', 'Gözləyir'],
                      ['approved', 'Təsdiqlənib'],
                      ['rejected', 'Rədd edilib'],
                      ['reversed', 'Geri çevrilib'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f[1]),
                          selected: _filter == f[0],
                          onSelected: (_) => setState(() => _filter = f[0]),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(child: Text('Əməliyyat yoxdur.'))
                    : RefreshIndicator(
                        onRefresh: () async => _reload(),
                        child: ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, i) {
                            final t = items[i];
                            final color = _statusColor(t.status);
                            return Card(
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                onTap: () => _openDetail(t, color),
                                title: Text(t.businessName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 2),
                                    Text(dateText(t.createdAt)),
                                    if (t.receiptRef.isNotEmpty)
                                      Text('Qəbz: ${t.receiptRef}'),
                                    if (t.status == 'rejected' &&
                                        t.rejectReason.isNotEmpty)
                                      Text(
                                        'Səbəb: ${t.rejectReason}',
                                        style: TextStyle(color: color),
                                      ),
                                  ],
                                ),
                                trailing: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(moneyText(t.gross),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 4),
                                    Text(t.statusLabel,
                                        style: TextStyle(
                                            fontSize: 12, color: color)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openDetail(Txn t, Color color) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.businessName,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            _row('Alış məbləği', moneyText(t.gross)),
            if (t.eligible != null)
              _row('Hesaba alınan', moneyText(t.eligible)),
            _row(
              'Komissiya',
              t.commission == null
                  ? 'Hələ hesablanmayıb'
                  : moneyText(t.commission),
            ),
            _row('Status', t.statusLabel, valueColor: color),
            if (t.receiptRef.isNotEmpty) _row('Qəbz', t.receiptRef),
            if (t.rejectReason.isNotEmpty) _row('Rədd səbəbi', t.rejectReason),
            _row('Tarix', dateText(t.createdAt)),
            const SizedBox(height: 8),
            Text(
              'Komissiya məbləği serverdə hesablanır.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(color: Theme.of(context).hintColor))),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.w600, color: valueColor)),
        ],
      ),
    );
  }
}
