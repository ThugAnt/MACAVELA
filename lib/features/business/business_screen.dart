import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';
import '../../data/receipt_requests_api.dart';
import '../../data/supabase_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import '../receipts/receipt_history_screen.dart';
import '../receipts/receipt_slip.dart';

/// Mağaza sahibinin "Çeklər" bölməsi: yalnız çeklər üçün iki kart —
/// cavab gözləyən çek sorğuları və çek tarixçəsi.
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key, required this.me});

  final GuideInfo me;

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  late Future<List<ReceiptRequest>> _reqFuture = _loadRequests();
  bool _busy = false;

  Future<List<ReceiptRequest>> _loadRequests() async {
    final biz = await Api.myBusinesses();
    return ReceiptRequestsApi.businessRequests(biz.map((b) => b.id).toList());
  }

  void _reload() {
    setState(() => _reqFuture = _loadRequests());
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openHistory(List<ReceiptRequest> history) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptHistoryScreen(items: history),
      ),
    );
    if (mounted) _reload();
  }

  /// Təsdiq = pul köçürməsi. Köçürmə yalnız çeki göndərən hesaba edilir.
  /// Sahib köçürməni tamamlamasa, çek pending qalır.
  Future<void> _approveRequest(ReceiptRequest r) async {
    final recipient =
        r.guideName.isEmpty ? context.tr('profile.guide') : r.guideName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('biz.transferTitle')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ctx.tr('biz.transferRecipient'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
              Text(
                recipient,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (r.guidePhone.isNotEmpty)
                Text(
                  r.guidePhone,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              const SizedBox(height: 12),
              Text(
                ctx.tr('biz.transferAmount'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
              Text(
                moneyText(r.amount),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                r.businessName,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                ctx.tr('biz.transferNote'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('biz.transferConfirm')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.transfer(r.id);
      if (!mounted) return;
      _toast(context.tr('biz.transferDone'));
      _reload();
    } catch (e) {
      _toast(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Rədd et — qeyd istəyə bağlıdır.
  Future<void> _rejectRequest(ReceiptRequest r) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('admin.rejectReceiptTitle')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: ctx.tr('biz.rejectNote'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('common.reject')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    final typed = controller.text.trim();
    final reason =
        typed.isEmpty ? context.tr('biz.rejectDefault') : typed;
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.reject(r.id, reason);
      if (!mounted) return;
      _toast(context.tr('admin.receiptRejected'));
      _reload();
    } catch (e) {
      _toast(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('receipts.header')),
        actions: [
          IconButton(
            tooltip: context.tr('common.refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<ReceiptRequest>>(
        future: _reqFuture,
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
                    Text(
                      Api.errorText(snap.error!),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _reload,
                      child: Text(context.tr('common.retry')),
                    ),
                  ],
                ),
              ),
            );
          }
          final all = snap.data ?? const <ReceiptRequest>[];
          final pending = all.where((r) => r.isPending).toList();
          final history = all.where((r) => !r.isPending).toList();
          final overdue = all.where((r) => r.isOverdue).length;

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: Column(
              children: [
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                // 1-ci kart (yuxarı yarı): cavab gözləyən çek sorğuları.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                    child: LuxuryCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.receipt_long_outlined,
                                  size: 20,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.tr('biz.receiptRequests',
                                        {'count': '${pending.length}'}),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (overdue > 0)
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 6),
                              child: Text(
                                context.tr('biz.overdueNote',
                                    {'count': '$overdue'}),
                                style: TextStyle(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          Expanded(
                            child: pending.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 8, 16, 16),
                                    child: Text(
                                      context.tr('admin.noReceiptRequests'),
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 4, 12, 12),
                                    itemCount: pending.length,
                                    itemBuilder: (context, i) {
                                      final req = pending[i];
                                      return _ReceiptRequestCard(
                                        request: req,
                                        onApprove: _busy
                                            ? null
                                            : () => _approveRequest(req),
                                        onReject: _busy
                                            ? null
                                            : () => _rejectRequest(req),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // 2-ci kart (aşağı yarı): çek tarixçəsi + son 2 əməliyyat.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                    child: LuxuryCard(
                      padding: EdgeInsets.zero,
                      onTap: () => _openHistory(history),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.history,
                                  size: 20,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${context.tr('receipts.history')} (${history.length})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: LuxuryColors.muted,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: history.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 8, 16, 16),
                                    child: Text(
                                      context.tr('receipts.historyEmpty'),
                                    ),
                                  )
                                : ListView(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 4, 12, 12),
                                    children: [
                                      for (final r in history.take(2))
                                        ReceiptHistoryTile(
                                          request: r,
                                          showGuideName: true,
                                          compact: true,
                                          onTap: () =>
                                              openReceiptRequestDetail(
                                            context,
                                            r,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Sahibə gələn çek sorğusu: çek görünüşü və qərar düymələri.
class _ReceiptRequestCard extends StatelessWidget {
  const _ReceiptRequestCard({
    required this.request,
    this.onApprove,
    this.onReject,
  });

  final ReceiptRequest request;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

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
    final showActions = onApprove != null || onReject != null;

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
        compactImage: true,
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (request.isRejected && request.rejectReason.isNotEmpty)
              Text(
                context.tr('requests.reason',
                    {'reason': request.rejectReason}),
                style: TextStyle(color: scheme.error),
              ),
            if (request.dueAt != null && !request.isCompleted)
              Text(
                context.tr('requests.dueDate',
                    {'date': dateText(request.dueAt)}),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (request.isOverdue)
              Text(
                context.tr('requests.overdue'),
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (showActions)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onReject != null)
                    TextButton(
                      onPressed: onReject,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                      child: Text(context.tr('common.reject')),
                    ),
                  if (onApprove != null)
                    FilledButton(
                      onPressed: onApprove,
                      child: Text(context.tr('biz.transferConfirm')),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
