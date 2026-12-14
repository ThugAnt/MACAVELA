import 'package:flutter/material.dart';

import '../../data/receipt_requests_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';

/// Bələdçinin çek sorğuları və onların statusu.
class MyReceiptRequestsScreen extends StatefulWidget {
  const MyReceiptRequestsScreen({super.key, this.initialMessage = ''});

  /// Göndərişdən sonra göstərilən qısa mesaj.
  final String initialMessage;

  @override
  State<MyReceiptRequestsScreen> createState() =>
      _MyReceiptRequestsScreenState();
}

class _MyReceiptRequestsScreenState extends State<MyReceiptRequestsScreen> {
  late Future<List<ReceiptRequest>> _future = ReceiptRequestsApi.myRequests();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final message = widget.initialMessage;
    if (message.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      });
    }
  }

  void _reload() {
    setState(() => _future = ReceiptRequestsApi.myRequests());
  }

  Future<void> _confirmReceived(ReceiptRequest r) async {
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.confirmReceived(r.id);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sorğu tamamlandı.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ReceiptRequestsApi.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Çek sorğularım'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<ReceiptRequest>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  ReceiptRequestsApi.errorText(snap.error!),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final items = snap.data ?? const <ReceiptRequest>[];
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Hələ çek sorğusu yoxdur.\nXəritədə mağazanı açıb '
                  '"Tələb et" düyməsini basın.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                for (final r in items)
                  _RequestCard(
                    request: r,
                    onReceived: r.isPaid ? () => _confirmReceived(r) : null,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, this.onReceived});

  final ReceiptRequest request;
  final VoidCallback? onReceived;

  Color _statusColor() {
    switch (request.status) {
      case 'approved':
        return const Color(0xFF2F9E44);
      case 'paid':
        return const Color(0xFF1971C2);
      case 'completed':
        return const Color(0xFF2F9E44);
      case 'rejected':
      case 'overdue':
        return const Color(0xFFC92A2A);
      default:
        return const Color(0xFFE8590C);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    request.businessName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  label: Text(request.statusLabel),
                  labelStyle: TextStyle(
                    color: _statusColor(),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Fiskal ID: ${request.fiscalId}'),
            Text('Məbləğ: ${moneyText(request.amount)}'),
            Text('Tarix: ${dateText(request.createdAt)}',
                style: Theme.of(context).textTheme.bodySmall),
            if (request.isOverdue)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Ödəniş gecikir.',
                  style: TextStyle(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (request.isRejected && request.rejectReason.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Səbəb: ${request.rejectReason}'),
              ),
            if (onReceived != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: onReceived,
                  icon: const Icon(Icons.check),
                  label: const Text('Aldım'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
