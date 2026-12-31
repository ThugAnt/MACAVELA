import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';
import '../../data/receipt_requests_api.dart';
import '../../data/supabase_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import '../map/add_store_screen.dart';
import '../profile/settings_screen.dart';
import '../receipts/receipt_slip.dart';

/// Obyekt nümayəndəsinin ekranı: bələdçi sorğularını təsdiqləmək / rədd etmək.
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key, required this.me});

  final GuideInfo me;

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  late Future<List<Biz>> _bizFuture = Api.myBusinesses();
  late Future<List<Txn>> _txFuture = _loadTx();
  late Future<List<ReceiptRequest>> _reqFuture = _loadRequests();
  late Future<int> _slotsFuture = Api.storeSlots();
  bool _busy = false;

  Future<List<Txn>> _loadTx() async {
    final biz = await Api.myBusinesses();
    return Api.businessTransactions(biz.map((b) => b.id).toList());
  }

  Future<List<ReceiptRequest>> _loadRequests() async {
    final biz = await Api.myBusinesses();
    return ReceiptRequestsApi.businessRequests(biz.map((b) => b.id).toList());
  }

  void _reload() {
    setState(() {
      _bizFuture = Api.myBusinesses();
      _txFuture = _loadTx();
      _reqFuture = _loadRequests();
      _slotsFuture = Api.storeSlots();
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          isBusinessOwner: true,
          ownerName: widget.me.fullName,
          canDeleteAccount: true,
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _addStore(List<Biz> stores, int slots) async {
    if (stores.length >= slots) {
      _toast(context.tr('biz.limit'));
      return;
    }
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddStoreScreen(
          initialCenter: LatLng(40.4093, 49.8671),
          ownerMode: true,
        ),
      ),
    );
    if (added == true) _reload();
  }

  Future<void> _deleteStore(Biz biz) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('biz.deleteStore')),
        content: Text(
          context.tr('biz.deleteStoreConfirm', {'name': biz.name}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteOwnBusiness(biz.id);
      _toast(context.tr('biz.storeDeleted'));
      _reload();
    } catch (e) {
      _toast(Api.errorText(e));
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _approve(Txn t) async {
    final controller =
        TextEditingController(text: (t.eligible ?? t.gross).toStringAsFixed(2));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('common.confirm')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('biz.guideAmount',
                {'amount': moneyText(t.gross)})),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.tr('biz.creditedAmount'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.tr('biz.commissionNote'),
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('common.cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.tr('common.confirm'))),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(controller.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast(context.tr('common.invalidAmount'));
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.approve(t.id, amount);
      _toast(context.tr('biz.txnApproved'));
      _reload();
    } catch (e) {
      _toast(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(Txn t) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('common.reject')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: context.tr('admin.reasonRequired'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('common.cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.reject')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _toast(context.tr('admin.reasonEmpty'));
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.reject(t.id, reason);
      _toast(context.tr('biz.txnRejected'));
      _reload();
    } catch (e) {
      _toast(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approveRequest(ReceiptRequest r) async {
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.approve(r.id);
      _toast(context.tr('biz.receiptApproved'));
      _reload();
    } catch (e) {
      _toast(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rejectRequest(ReceiptRequest r) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('admin.rejectReceiptTitle')),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: context.tr('admin.reasonRequired'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('common.cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.reject')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _toast(context.tr('admin.reasonEmpty'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.reject(r.id, reason);
      _toast(context.tr('admin.receiptRejected'));
      _reload();
    } catch (e) {
      _toast(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markPaid(ReceiptRequest r) async {
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.markPaid(r.id);
      _toast(context.tr('biz.paymentMarked'));
      _reload();
    } catch (e) {
      _toast(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('receipts.header')),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<Txn>>(
        future: _txFuture,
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
                        onPressed: _reload,
                        child: Text(context.tr('common.retry'))),
                  ],
                ),
              ),
            );
          }
          final all = snap.data ?? const <Txn>[];
          final pending = all.where((t) => t.status == 'pending').toList();
          final history = all.where((t) => t.status != 'pending').toList();

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                FutureBuilder<List<Biz>>(
                  future: _bizFuture,
                  builder: (context, b) {
                    final items = b.data ?? const <Biz>[];
                    return FutureBuilder<int>(
                      future: _slotsFuture,
                      builder: (context, s) {
                        final slots = s.data ?? 1;
                        final canAdd = items.length < slots;
                        return LuxuryCard(
                          padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                          child: Column(
                            children: [
                              if (items.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(context.tr('biz.noStores')),
                                  ),
                                )
                              else
                                for (var i = 0; i < items.length; i++) ...[
                                  if (i > 0)
                                    const Divider(height: 1, indent: 68),
                                  LuxuryRow(
                                    icon: Icons.storefront_outlined,
                                    title: items[i].name,
                                    subtitle:
                                        '${items[i].categoryLabel} · ${items[i].address}',
                                    trailing: IconButton(
                                      tooltip: context.tr('biz.deleteStore'),
                                      onPressed: () => _deleteStore(items[i]),
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: LuxuryColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              const SizedBox(height: 12),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: canAdd
                                    ? SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _addStore(items, slots),
                                          icon: const Icon(Icons.add),
                                          label: Text(
                                              context.tr('add.title')),
                                        ),
                                      )
                                    : SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton.icon(
                                          onPressed: _openSettings,
                                          icon: const Icon(
                                            Icons.send_outlined,
                                          ),
                                          label: Text(
                                              context.tr('biz.secondStoreAsk')),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 18),
                FutureBuilder<List<ReceiptRequest>>(
                  future: _reqFuture,
                  builder: (context, r) {
                    if (r.hasError) {
                      return Text(ReceiptRequestsApi.errorText(r.error!));
                    }
                    final requests = r.data ?? const <ReceiptRequest>[];
                    final waiting =
                        requests.where((e) => e.isPending).toList();
                    final others =
                        requests.where((e) => !e.isPending).toList();
                    final overdue =
                        requests.where((e) => e.isOverdue).length;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('biz.receiptRequests',
                              {'count': '${waiting.length}'}),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (overdue > 0)
                          LuxuryCard(padding: EdgeInsets.zero,
                            fill: Theme.of(context).colorScheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                context.tr('biz.overdueNote',
                                    {'count': '$overdue'}),
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        if (waiting.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(context.tr('admin.noReceiptRequests')),
                          )
                        else
                          for (final req in waiting)
                            _ReceiptRequestCard(
                              request: req,
                              onApprove: () => _approveRequest(req),
                              onReject: () => _rejectRequest(req),
                            ),
                        if (others.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          for (final req in others.take(20))
                            _ReceiptRequestCard(
                              request: req,
                              onPaid: req.isApproved
                                  ? () => _markPaid(req)
                                  : null,
                            ),
                        ],
                        const SizedBox(height: 18),
                      ],
                    );
                  },
                ),
                Text(
                    context.tr('biz.pendingTxns',
                        {'count': '${pending.length}'}),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (pending.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(context.tr('biz.noPendingTxns')),
                  )
                else
                  for (final t in pending)
                    _PendingCard(
                      txn: t,
                      onApprove: () => _approve(t),
                      onReject: () => _reject(t),
                    ),
                const SizedBox(height: 24),
                Text(context.tr('biz.history'),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (history.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(context.tr('biz.historyEmpty')),
                  )
                else
                  for (final t in history.take(40))
                    LuxuryCard(padding: EdgeInsets.zero, 
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          t.status == 'approved'
                              ? Icons.check_circle_outline
                              : Icons.cancel_outlined,
                          color: t.status == 'approved'
                              ? LuxuryColors.success
                              : LuxuryColors.danger,
                        ),
                        title: Text(t.guideName.isEmpty
                            ? context.tr('profile.guide')
                            : t.guideName),
                        subtitle: Text(
                          '${dateText(t.createdAt)} · ${t.statusLabel}'
                          '${t.rejectReason.isEmpty ? '' : ' · ${t.rejectReason}'}',
                        ),
                        trailing: Text(moneyText(t.eligible ?? t.gross)),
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

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.txn,
    required this.onApprove,
    required this.onReject,
  });

  final Txn txn;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return LuxuryCard(padding: EdgeInsets.zero, 
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              txn.guideName.isEmpty
                  ? context.tr('profile.guide')
                  : txn.guideName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (txn.guideCode.isNotEmpty)
              Text(context.tr('biz.code', {'code': txn.guideCode}),
                  style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(context.tr('biz.amount',
                {'amount': moneyText(txn.gross)})),
            if (txn.receiptRef.isNotEmpty)
              Text(context.tr('biz.receiptRef',
                  {'ref': txn.receiptRef})),
            Text(dateText(txn.createdAt),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onReject,
                  style: TextButton.styleFrom(foregroundColor: Colors.red[700]),
                  child: Text(context.tr('common.reject')),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: onApprove,
                  child: Text(context.tr('common.confirm')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sahibə gələn çek sorğusu: çek görünüşü (şəkil, fiskal ID, məbləğ,
/// bələdçinin adı və nömrəsi, tarix-saat) və qərar düymələri.
class _ReceiptRequestCard extends StatelessWidget {
  const _ReceiptRequestCard({
    required this.request,
    this.onApprove,
    this.onReject,
    this.onPaid,
  });

  final ReceiptRequest request;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onPaid;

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
    final showActions =
        onApprove != null || onReject != null || onPaid != null;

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
                      child: Text(context.tr('common.confirm')),
                    ),
                  if (onPaid != null)
                    FilledButton.icon(
                      onPressed: onPaid,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: Text(context.tr('biz.paid')),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
