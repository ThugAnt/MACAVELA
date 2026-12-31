import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../data/admin_api.dart';
import '../../data/admin_ops_api.dart';
import '../../data/notifications_api.dart';
import '../../data/receipt_requests_api.dart';
import '../../data/supabase_api.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';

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
  bool _superAdmin = false;

  @override
  void initState() {
    super.initState();
    AdminOpsApi.isSuperAdmin().then((v) {
      if (mounted) setState(() => _superAdmin = v);
    });
  }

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

  /// Keçmiş (cavablandırılmış) çek sorğuları tarixçəsini açır.
  Future<void> _openReceiptHistory(List<ReceiptRequest> items) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ReceiptHistoryScreen(items: items),
      ),
    );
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
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.reject')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final reason = controller.text.trim();
    if (reason.isEmpty) {
      _snack(context.tr('admin.reasonEmpty'));
      return;
    }
    await _run(
      () => ReceiptRequestsApi.reject(request.id, reason),
      context.tr('admin.receiptRejected'),
    );
  }

  Future<void> _replyAppeal(AdminAppeal appeal) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('admin.reply')),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: context.tr('admin.replyRequired'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.send')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final text = controller.text.trim();
    if (text.isEmpty) {
      _snack(context.tr('admin.replyEmpty'));
      return;
    }
    await _run(
      () => AdminAppealsApi.reply(appeal.id, text),
      context.tr('admin.replySent'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('nav.requests')),
          actions: [
            IconButton(
              tooltip: context.tr('common.refresh'),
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
                        child: Text(context.tr('common.retry')),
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
            final pastReceipts =
                data.receipts.where((r) => !r.isPending).toList();

            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                children: [
                  Text(
                    context.tr('admin.pendingTotal', {'total': '${data.total}'}),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (_busy) const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 10),
                  _Section(
                    title: context.tr('appeal.adminTitle'),
                    icon: Icons.mark_email_unread_outlined,
                    empty: context.tr('appeal.none'),
                    children: [
                      for (final a in data.appeals)
                        _RequestBox(
                          title: a.displayName,
                          lines: [a.message],
                          onApprove: () => _run(
                            () => AdminAppealsApi.decide(a.id, approved: true),
                            context.tr('appeal.accepted'),
                          ),
                          onReply: () => _replyAppeal(a),
                          onReject: () => _run(
                            () => AdminAppealsApi.decide(a.id, approved: false),
                            context.tr('appeal.closed'),
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: context.tr('admin.receiptRequests'),
                    icon: Icons.receipt_long_outlined,
                    trailing: IconButton(
                      tooltip: context.tr('admin.receiptHistory'),
                      onPressed: () => _openReceiptHistory(pastReceipts),
                      icon: const Icon(Icons.history, size: 20),
                    ),
                    empty: context.tr('admin.noReceiptRequests'),
                    children: [
                      for (final r in pendingReceipts)
                        _RequestBox(
                          title: r.guideName.isEmpty
                              ? context.tr('profile.guide')
                              : r.guideName,
                          lines: [
                            '${r.businessName} · ${moneyText(r.amount)}',
                            context.tr('admin.fiscalIdLine',
                                {'id': r.fiscalId}),
                            if (r.guidePhone.isNotEmpty) r.guidePhone,
                            if (r.createdAt != null)
                              dateText(r.createdAt),
                          ],
                          onApprove: () => _run(
                            () => ReceiptRequestsApi.approve(r.id),
                            context.tr('admin.receiptApproved'),
                          ),
                          onReject: () => _rejectReceipt(r),
                        ),
                    ],
                  ),
                  _Section(
                    title: context.tr('admin.accountRequests'),
                    icon: Icons.verified_user_outlined,
                    empty: context.tr('admin.noAccountRequests'),
                    children: [
                      for (final a in data.accounts)
                        _RequestBox(
                          title: a.displayName,
                          lines: [
                            context.tr('admin.regRole',
                                {'role': a.roleLabel}),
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
                                  context.tr('admin.accountApproved',
                                      {'role': context.tr('profile.guide')}),
                                ),
                                child: Text(context.tr('profile.guide')),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _run(
                                  () => AdminApi.setVerification(
                                    a.userId,
                                    approved: true,
                                    role: 'business',
                                  ),
                                  context.tr('admin.accountApproved',
                                      {'role': context.tr('role.business')}),
                                ),
                                child: Text(context.tr('role.business')),
                              ),
                              if (_superAdmin)
                                FilledButton.tonal(
                                  onPressed: () => _run(
                                    () => AdminApi.setVerification(
                                      a.userId,
                                      approved: true,
                                      role: 'admin',
                                    ),
                                    context.tr('admin.accountApproved',
                                        {'role': context.tr('role.admin')}),
                                  ),
                                  child: Text(context.tr('role.admin')),
                                ),
                            ],
                          ),
                          onReject: () => _run(
                            () => AdminApi.setVerification(
                              a.userId,
                              approved: false,
                            ),
                            context.tr('admin.accountRejected'),
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: context.tr('admin.storeRequests'),
                    icon: Icons.add_business_outlined,
                    empty: context.tr('admin.noStoreRequests'),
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
                            context.tr('admin.storeApproved'),
                          ),
                          onReject: () => _run(
                            () => AdminApi.decideStoreRequest(
                              s,
                              approved: false,
                            ),
                            context.tr('admin.storeRejected'),
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: context.tr('admin.extensionRequestsShort'),
                    icon: Icons.event_repeat,
                    empty: context.tr('admin.noExtensionRequests'),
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
                            context.tr('admin.extensionApproved'),
                          ),
                          onReject: () => _run(
                            () => AdminApi.decideExtension(
                              e,
                              approved: false,
                            ),
                            context.tr('admin.extensionRejected'),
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

/// Çek sorğuları tarixçəsi: cavab verilmiş (təsdiq / rədd) çeklər.
class _ReceiptHistoryScreen extends StatelessWidget {
  const _ReceiptHistoryScreen({required this.items});

  final List<ReceiptRequest> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('admin.receiptHistoryTitle'))),
      body: items.isEmpty
          ? Center(child: Text(context.tr('admin.noReceiptHistory')))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final r = items[i];
                return Card(
                  child: ListTile(
                    leading: Icon(
                      r.isRejected
                          ? Icons.cancel_outlined
                          : Icons.check_circle_outline,
                      color: r.isRejected
                          ? LuxuryColors.danger
                          : LuxuryColors.success,
                    ),
                    title: Text(
                      '${r.guideName.isEmpty ? context.tr('profile.guide') : r.guideName}'
                      ' · ${r.businessName}',
                    ),
                    subtitle: Text(
                      '${moneyText(r.amount)} · ${r.statusLabel}'
                      '${r.rejectReason.isEmpty ? '' : ' · ${r.rejectReason}'}'
                      '${r.createdAt == null ? '' : ' · ${dateText(r.createdAt)}'}',
                    ),
                  ),
                );
              },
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
    this.trailing,
  });

  final String title;
  final IconData icon;
  final String empty;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LuxuryCard(padding: EdgeInsets.zero, 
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
                if (trailing != null) trailing!,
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
                    child: Text(context.tr('admin.reply')),
                  ),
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
                    child: Text(context.tr('common.approve')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
