import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import '../../data/notifications_api.dart';
import '../../data/receipt_requests_api.dart';
import '../../data/supabase_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';

class _AdminData {
  const _AdminData({
    required this.appeals,
    required this.receipts,
    required this.accounts,
    required this.stores,
    required this.extensions,
  });

  final List<AdminAppeal> appeals;
  final List<ReceiptRequest> receipts;
  final List<AccountRequest> accounts;
  final List<StoreRequest> stores;
  final List<ExtensionRequest> extensions;

  int get total =>
      appeals.length +
      receipts.where((r) => r.isPending).length +
      accounts.length +
      stores.length +
      extensions.length;
}

/// Admin üçün "Sorğular" bölməsi: adminə gələn bütün sorğular bir yerdə.
class AdminRequestsScreen extends StatefulWidget {
  const AdminRequestsScreen({super.key});

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  late Future<_AdminData> _future = _load();
  bool _busy = false;

  Future<_AdminData> _load() async {
    final results = await Future.wait<Object>([
      AdminAppealsApi.pending(),
      ReceiptRequestsApi.allRequests(),
      AdminApi.accountRequests(),
      AdminApi.storeRequests(),
      AdminApi.extensionRequests(),
    ]);
    return _AdminData(
      appeals: results[0] as List<AdminAppeal>,
      receipts: results[1] as List<ReceiptRequest>,
      accounts: results[2] as List<AccountRequest>,
      stores: results[3] as List<StoreRequest>,
      extensions: results[4] as List<ExtensionRequest>,
    );
  }

  void _reload() {
    setState(() => _future = _load());
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _snack(done);
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rejectReceipt(ReceiptRequest request) async {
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
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rədd et'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _snack('Səbəbi yazın.');
      return;
    }
    await _run(
      () => ReceiptRequestsApi.reject(request.id, reason),
      'Çek rədd edildi.',
    );
  }

  Future<void> _replyAppeal(AdminAppeal appeal) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cavab ver'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Cavab (məcburidir)',
            border: OutlineInputBorder(),
          ),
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
    final text = controller.text.trim();
    if (text.isEmpty) {
      _snack('Cavabı yazın.');
      return;
    }
    await _run(
      () => AdminAppealsApi.reply(appeal.id, text),
      'Cavab göndərildi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sorğular'),
          actions: [
            IconButton(
              tooltip: 'Yenilə',
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<_AdminData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(Api.errorText(snap.error!),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _reload,
                        child: const Text('Yenidən'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final data = snap.data;
            if (data == null) return const SizedBox.shrink();

            final pendingReceipts =
                data.receipts.where((r) => r.isPending).toList();
            final otherReceipts =
                data.receipts.where((r) => !r.isPending).take(20).toList();

            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                children: [
                  Text(
                    'Gözləyən sorğu: ${data.total}',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (_busy) const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 10),
                  _Section(
                    title: 'Adminə müraciətlər',
                    icon: Icons.mark_email_unread_outlined,
                    empty: 'Müraciət yoxdur.',
                    children: [
                      for (final a in data.appeals)
                        _RequestBox(
                          title: a.displayName,
                          lines: [a.message],
                          onApprove: () => _run(
                            () => AdminAppealsApi.decide(a.id, approved: true),
                            'Müraciət qeydə alındı.',
                          ),
                          onReply: () => _replyAppeal(a),
                          onReject: () => _run(
                            () => AdminAppealsApi.decide(a.id, approved: false),
                            'Müraciət bağlandı.',
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'Çek sorğuları',
                    icon: Icons.receipt_long_outlined,
                    empty: 'Gözləyən çek sorğusu yoxdur.',
                    children: [
                      for (final r in pendingReceipts)
                        _RequestBox(
                          title: r.guideName.isEmpty ? 'Bələdçi' : r.guideName,
                          lines: [
                            '${r.businessName} · ${moneyText(r.amount)}',
                            'Fiskal ID: ${r.fiscalId}',
                            if (r.guidePhone.isNotEmpty) r.guidePhone,
                            if (r.createdAt != null)
                              dateText(r.createdAt),
                          ],
                          onApprove: () => _run(
                            () => ReceiptRequestsApi.approve(r.id),
                            'Çek təsdiqləndi.',
                          ),
                          onReject: () => _rejectReceipt(r),
                        ),
                      for (final r in otherReceipts)
                        ListTile(
                          dense: true,
                          leading: Icon(
                            r.isRejected
                                ? Icons.cancel_outlined
                                : Icons.check_circle_outline,
                            color: r.isRejected
                                ? const Color(0xFFC92A2A)
                                : const Color(0xFF2F9E44),
                          ),
                          title: Text(
                            '${r.guideName.isEmpty ? 'Bələdçi' : r.guideName}'
                            ' · ${r.businessName}',
                          ),
                          subtitle: Text(
                            '${moneyText(r.amount)} · ${r.statusLabel}'
                            '${r.rejectReason.isEmpty ? '' : ' · ${r.rejectReason}'}',
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'Hesab sorğuları',
                    icon: Icons.verified_user_outlined,
                    empty: 'Yeni hesab sorğusu yoxdur.',
                    children: [
                      for (final a in data.accounts)
                        _RequestBox(
                          title: a.displayName,
                          lines: [
                            'Qeydiyyat: ${a.roleLabel}',
                            if (a.phone.isNotEmpty) a.phone,
                            if (a.email.isNotEmpty) a.email,
                          ],
                          extra: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonal(
                                onPressed: () => _run(
                                  () => AdminApi.setVerification(
                                    a.userId,
                                    approved: true,
                                    role: 'guide',
                                  ),
                                  'Hesab bələdçi kimi təsdiqləndi.',
                                ),
                                child: const Text('Bələdçi'),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _run(
                                  () => AdminApi.setVerification(
                                    a.userId,
                                    approved: true,
                                    role: 'business',
                                  ),
                                  'Hesab mağaza sahibi kimi təsdiqləndi.',
                                ),
                                child: const Text('Mağaza sahibi'),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _run(
                                  () => AdminApi.setVerification(
                                    a.userId,
                                    approved: true,
                                    role: 'admin',
                                  ),
                                  'Hesab admin kimi təsdiqləndi.',
                                ),
                                child: const Text('Admin'),
                              ),
                            ],
                          ),
                          onReject: () => _run(
                            () => AdminApi.setVerification(
                              a.userId,
                              approved: false,
                            ),
                            'Hesab rədd edildi.',
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'Mağaza sorğuları',
                    icon: Icons.add_business_outlined,
                    empty: 'Gözləyən mağaza sorğusu yoxdur.',
                    children: [
                      for (final s in data.stores)
                        _RequestBox(
                          title: s.displayName,
                          lines: [
                            s.message,
                            if (s.note.isNotEmpty) s.note,
                          ],
                          onApprove: () => _run(
                            () => AdminApi.decideStoreRequest(
                              s,
                              approved: true,
                            ),
                            'Mağaza icazəsi verildi.',
                          ),
                          onReject: () => _run(
                            () => AdminApi.decideStoreRequest(
                              s,
                              approved: false,
                            ),
                            'Mağaza sorğusu rədd edildi.',
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'Uzatma sorğuları',
                    icon: Icons.event_repeat,
                    empty: 'Gözləyən uzatma sorğusu yoxdur.',
                    children: [
                      for (final e in data.extensions)
                        _RequestBox(
                          title: e.displayName,
                          lines: [e.message],
                          onApprove: () => _run(
                            () => AdminApi.decideExtension(
                              e,
                              approved: true,
                            ),
                            'Müddət 1 il uzadıldı.',
                          ),
                          onReject: () => _run(
                            () => AdminApi.decideExtension(
                              e,
                              approved: false,
                            ),
                            'Uzatma sorğusu rədd edildi.',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.empty,
    required this.children,
  });

  final String title;
  final IconData icon;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$title (${children.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  empty,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }
}

class _RequestBox extends StatelessWidget {
  const _RequestBox({
    required this.title,
    required this.lines,
    this.extra,
    this.onApprove,
    this.onReject,
    this.onReply,
  });

  final String title;
  final List<String> lines;
  final Widget? extra;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onReply;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          for (final line in lines)
            if (line.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  line,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          if (extra != null) ...[
            const SizedBox(height: 8),
            extra!,
          ],
          if (onApprove != null || onReject != null || onReply != null) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              runSpacing: 4,
              children: [
                if (onReply != null)
                  TextButton(
                    onPressed: onReply,
                    child: const Text('Cavab ver'),
                  ),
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
                    child: const Text('Təsdiq et'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
