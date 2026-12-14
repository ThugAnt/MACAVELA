import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/receipt_requests_api.dart';
import '../../data/supabase_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import '../map/add_store_screen.dart';
import '../profile/settings_screen.dart';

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
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _addStore(List<Biz> stores, int slots) async {
    if (stores.length >= slots) {
      _toast('1 mağaza limitiniz var. Ayarlardan adminə sorğu göndərin.');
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
        title: const Text('Mağazanı sil'),
        content: Text(
          '${biz.name} silinsin? Mağaza və məhsulları istifadəçilərə '
          'görünməyəcək. Yenidən mağaza yaratmaq üçün adminə sorğu '
          'göndərməlisiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteOwnBusiness(biz.id);
      _toast('Mağaza silindi.');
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
        title: const Text('Təsdiqlə'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bələdçinin yazdığı məbləğ: ${moneyText(t.gross)}'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Hesaba alınan məbləğ (AZN)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Komissiya serverdə hesablanır.',
              style: TextStyle(fontSize: 12),
            ),
          ],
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
    final amount = double.tryParse(controller.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast('Məbləği düzgün yazın.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.approve(t.id, amount);
      _toast('Əməliyyat təsdiqləndi.');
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
        title: const Text('Rədd et'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Səbəb (məcburidir)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ləğv et')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rədd et'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _toast('Səbəbi yazın.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.reject(t.id, reason);
      _toast('Əməliyyat rədd edildi.');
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
      _toast('Çek təsdiqləndi. Ödənişi gün sonuna qədər edin.');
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
        title: const Text('Çeki rədd et'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Səbəb (məcburidir)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ləğv et')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rədd et'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _toast('Səbəbi yazın.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.reject(r.id, reason);
      _toast('Çek rədd edildi.');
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
      _toast('Ödəniş qeyd olundu. Bələdçi "Aldım" düyməsini basmalıdır.');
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
        title: const Text('Mağaza paneli'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
          IconButton(
            tooltip: 'Ayarlar',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
              onPressed: () => Api.signOut(), icon: const Icon(Icons.logout)),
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
                        onPressed: _reload, child: const Text('Yenidən')),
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
                        return Card(
                          child: Column(
                            children: [
                              if (items.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Mağazanız yoxdur. İlk mağazanızı əlavə '
                                      'edin.',
                                    ),
                                  ),
                                )
                              else
                                for (final biz in items)
                                  ListTile(
                                    leading: const Icon(Icons.storefront),
                                    title: Text(biz.name),
                                    subtitle: Text(
                                      '${biz.categoryLabel} · ${biz.address}',
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Mağazanı sil',
                                      onPressed: () => _deleteStore(biz),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                      ),
                                    ),
                                  ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: canAdd
                                    ? SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _addStore(items, slots),
                                          icon: const Icon(Icons.add),
                                          label: const Text(
                                            'Mağaza əlavə et',
                                          ),
                                        ),
                                      )
                                    : SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton.icon(
                                          onPressed: _openSettings,
                                          icon: const Icon(
                                            Icons.send_outlined,
                                          ),
                                          label: const Text(
                                            'İkinci mağaza üçün ayarlardan '
                                            'adminə müraciət et',
                                          ),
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
                          'Çek sorğuları (${waiting.length})',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (overdue > 0)
                          Card(
                            color: Theme.of(context).colorScheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                'Xatırlatma: $overdue çekin ödənişi gecikir.',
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
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Text('Gözləyən çek sorğusu yoxdur.'),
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
                Text('Təsdiq gözləyən sorğular (${pending.length})',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (pending.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Gözləyən sorğu yoxdur.'),
                  )
                else
                  for (final t in pending)
                    _PendingCard(
                      txn: t,
                      onApprove: () => _approve(t),
                      onReject: () => _reject(t),
                    ),
                const SizedBox(height: 24),
                Text('Keçmiş əməliyyatlar',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Tarixçə boşdur.'),
                  )
                else
                  for (final t in history.take(40))
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          t.status == 'approved'
                              ? Icons.check_circle_outline
                              : Icons.cancel_outlined,
                          color: t.status == 'approved'
                              ? const Color(0xFF2F9E44)
                              : const Color(0xFFC92A2A),
                        ),
                        title:
                            Text(t.guideName.isEmpty ? 'Bələdçi' : t.guideName),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              txn.guideName.isEmpty ? 'Bələdçi' : txn.guideName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (txn.guideCode.isNotEmpty)
              Text('Kod: ${txn.guideCode}',
                  style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text('Məbləğ: ${moneyText(txn.gross)}'),
            if (txn.receiptRef.isNotEmpty) Text('Qəbz: ${txn.receiptRef}'),
            Text(dateText(txn.createdAt),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onReject,
                  style: TextButton.styleFrom(foregroundColor: Colors.red[700]),
                  child: const Text('Rədd et'),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: onApprove,
                  child: const Text('Təsdiqlə'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sahibə gələn bir çek sorğusu: şəkil, fiskal ID, məbləğ, bələdçi,
/// tarix və saat. Təsdiqlənmiş sorğu üçün "Ödədim" düyməsi var.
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
        return const Color(0xFF2F9E44);
      case 'paid':
        return const Color(0xFF1971C2);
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
    final image = request.imageUrl.isEmpty
        ? Container(
            width: 78,
            height: 78,
            color: scheme.surfaceContainerHighest,
            child: const Icon(Icons.receipt_long_outlined),
          )
        : Image.network(
            request.imageUrl,
            width: 78,
            height: 78,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 78,
              height: 78,
              color: scheme.surfaceContainerHighest,
              child: const Icon(Icons.image_not_supported_outlined),
            ),
          );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: image,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              request.guideName.isEmpty
                                  ? 'Bələdçi'
                                  : request.guideName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Chip(
                            label: Text(request.statusLabel),
                            labelStyle: TextStyle(
                              color: _statusColor(),
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      Text('Fiskal ID: ${request.fiscalId}'),
                      Text('Məbləğ: ${moneyText(request.amount)}'),
                      Text(
                        '${request.businessName} · ${dateText(request.createdAt)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (request.isRejected &&
                          request.rejectReason.isNotEmpty)
                        Text('Səbəb: ${request.rejectReason}'),
                      if (request.dueAt != null && !request.isCompleted)
                        Text(
                          'Ödəniş tarixi: ${dateText(request.dueAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (onApprove != null || onReject != null || onPaid != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onReject != null)
                    TextButton(
                      onPressed: onReject,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                      child: const Text('Rədd et'),
                    ),
                  if (onApprove != null)
                    FilledButton(
                      onPressed: onApprove,
                      child: const Text('Təsdiqlə'),
                    ),
                  if (onPaid != null)
                    FilledButton.icon(
                      onPressed: onPaid,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Ödədim'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
