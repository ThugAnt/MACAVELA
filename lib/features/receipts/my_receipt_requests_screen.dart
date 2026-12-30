import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../data/receipt_requests_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import 'receipt_slip.dart';
import '../../core/app_theme.dart';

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
        SnackBar(content: Text(context.tr('requests.completed'))),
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
        title: Text(context.tr('requests.mine')),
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
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.tr('requests.emptyMine'),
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
      case 'completed':
        return LuxuryColors.success;
      case 'paid':
        return LuxuryColors.info;
      case 'rejected':
      case 'overdue':
        return LuxuryColors.danger;
      default:
        return LuxuryColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ReceiptSlip(
        businessName: request.businessName,
        fiscalId: request.fiscalId,
        amount: request.amount,
        guideName: request.guideName,
        guidePhone: request.guidePhone,
        createdAt: request.createdAt,
        imageUrl: request.imageUrl,
        statusLabel: request.statusLabel,
        statusColor: _statusColor(),
        note: request.note,
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (request.isOverdue)
              Text(
                context.tr('requests.overdue'),
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (request.isRejected && request.rejectReason.isNotEmpty)
              Text(context.tr('requests.reason',
                  {'reason': request.rejectReason})),
            if (request.dueAt != null && !request.isCompleted)
              Text(
                context.tr('requests.dueDate',
                    {'date': dateText(request.dueAt)}),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (onReceived != null)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: onReceived,
                  icon: const Icon(Icons.check),
                  label: Text(context.tr('requests.received')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
