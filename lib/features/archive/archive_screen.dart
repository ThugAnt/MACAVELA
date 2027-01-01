import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
import '../../data/app_events.dart';
import '../../data/receipt_requests_api.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';
import '../../models/receipt_request.dart';
import '../receipts/receipt_history_screen.dart';
import '../receipts/receipt_slip.dart';
import 'receipt_pdf.dart';
import 'receipt_tile.dart';

class _ArchiveData {
  const _ArchiveData({required this.transactions, required this.requests});

  final List<GuideTransaction> transactions;
  final List<ReceiptRequest> requests;
}

/// Bələdçinin Çeklər bölməsi: cavab gözləyən çek sorğuları,
/// cavalandırılmış çek sorğuları və keçmiş əməliyyatlar.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  bool _exporting = false;
  bool _busy = false;
  late Future<_ArchiveData> _future = _load();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<_ArchiveData> _load() async {
    final results = await Future.wait<Object>([
      Repository.transactions(),
      ReceiptRequestsApi.myRequests(),
    ]);
    final txns = results[0] as List<GuideTransaction>;
    await AppEvents.checkNewReceipts(txns);
    return _ArchiveData(
      transactions: txns,
      requests: results[1] as List<ReceiptRequest>,
    );
  }

  void _reload() {
    setState(() => _future = _load());
  }

  bool _txMatches(GuideTransaction t, String q) {
    final hay = <String>[
      t.businessName,
      t.touristName,
      t.id,
      context.tr(t.statusKey),
      formatDateTime(t.createdAt),
      formatDate(t.createdAt),
      t.grossAmount.toString(),
      t.commission?.toString() ?? '',
      ...t.items.map((item) => item.name),
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  bool _requestMatches(ReceiptRequest r, String q) {
    final hay = <String>[
      r.businessName,
      r.fiscalId,
      r.guideName,
      r.guidePhone,
      r.amount.toStringAsFixed(2),
      r.statusLabel,
      r.rejectReason,
      if (r.createdAt != null) formatDateTime(r.createdAt!),
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  List<String> _suggestions(
    List<GuideTransaction> txns,
    List<ReceiptRequest> reqs,
    String q,
  ) {
    final out = <String>{};
    for (final t in txns) {
      for (final f in <String>[t.businessName, t.touristName, t.id]) {
        final lower = f.toLowerCase();
        if (f.isNotEmpty && lower.contains(q) && lower != q) out.add(f);
      }
      if (out.length >= 6) break;
    }
    for (final r in reqs) {
      for (final f in <String>[r.businessName, r.fiscalId, r.guideName]) {
        final lower = f.toLowerCase();
        if (f.isNotEmpty && lower.contains(q) && lower != q) out.add(f);
      }
      if (out.length >= 6) break;
    }
    return out.take(6).toList();
  }

  Future<void> _export(List<GuideTransaction> items) async {
    if (_exporting) return;
    if (items.isEmpty) {
      _snack(context.tr('receipts.pdfEmpty'));
      return;
    }
    setState(() => _exporting = true);
    try {
      await ReceiptPdf.share(
        receipts: items,
        language: context.appLanguage,
        filename: 'macavela-cekler.pdf',
      );
    } catch (e) {
      if (mounted) {
        _snack(context.tr('receipts.pdfFailed', {'error': '$e'}));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _confirmReceived(ReceiptRequest r) async {
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.confirmReceived(r.id);
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openHistory(List<ReceiptRequest> answered) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptHistoryScreen(
          items: answered,
          showGuideName: false,
        ),
      ),
    );
    if (mounted) _reload();
  }

  Color _statusColor(ReceiptRequest r) {
    switch (r.status) {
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
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: FutureBuilder<_ArchiveData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const AppSkeletonList(count: 6);
            }
            if (snap.hasError) {
              return AppErrorState(
                message: snap.error.toString(),
                onRetry: _reload,
              );
            }
            final data = snap.data ??
                const _ArchiveData(
                  transactions: <GuideTransaction>[],
                  requests: <ReceiptRequest>[],
                );
            final query = _query.trim().toLowerCase();
            final sorted = <GuideTransaction>[...data.transactions]
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            final filtered = query.isEmpty
                ? sorted
                : sorted.where((t) => _txMatches(t, query)).toList();
            final awaiting = data.requests
                .where((r) => !r.isCompleted && !r.isRejected)
                .where((r) => query.isEmpty || _requestMatches(r, query))
                .toList();
            final answeredAll = data.requests
                .where((r) => r.isCompleted || r.isRejected)
                .toList();
            final answered = answeredAll
                .where((r) => query.isEmpty || _requestMatches(r, query))
                .toList();
            final showSuggestions =
                _searchFocus.hasFocus && query.isNotEmpty;
            final matchedRequests = query.isEmpty
                ? const <ReceiptRequest>[]
                : data.requests
                    .where((r) => _requestMatches(r, query))
                    .toList();
            final suggestions = showSuggestions
                ? _suggestions(filtered, matchedRequests, query)
                : const <String>[];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('receipts.header'),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        context.tr('receipts.count', {
                          'count': '${filtered.length}',
                        }),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      IconButton(
                        tooltip: context.tr('receipts.pdfAll'),
                        onPressed:
                            _exporting ? null : () => _export(filtered),
                        icon: _exporting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.picture_as_pdf_outlined),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Text(
                    context.tr('receipts.hint'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _search,
                    focusNode: _searchFocus,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('receipts.searchHint'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: context.tr('receipts.searchClear'),
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                      filled: true,
                      fillColor: AppPalette.of(context).glassStrong,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(
                          color: AppPalette.of(context).glassBorder,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(
                          color: AppPalette.of(context).glassBorder,
                        ),
                      ),
                    ),
                  ),
                ),
                if (showSuggestions)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: LuxuryCard(
                      padding: EdgeInsets.zero,
                      child: suggestions.isEmpty
                          ? ListTile(
                              dense: true,
                              leading: const Icon(Icons.search_off),
                              title: Text(context.tr('receipts.searchEmpty')),
                            )
                          : Column(
                              children: [
                                for (final s in suggestions)
                                  ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.search, size: 20),
                                    title: Text(
                                      s,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onTap: () {
                                      _search.text = s;
                                      setState(() => _query = s);
                                      _searchFocus.unfocus();
                                    },
                                  ),
                              ],
                            ),
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 2, bottom: 24),
                    children: [
                      // 1-ci hissə: cavab gözləyən çek sorğuları.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        child: LuxuryCard(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 4, 14, 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.hourglass_top_outlined,
                                      size: 18,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        context.tr(
                                            'receipts.pendingRequests'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${awaiting.length}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (awaiting.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 4, 14, 10),
                                  child: Text(
                                    context.tr('requests.noneActive'),
                                  ),
                                )
                              else
                                for (final r in awaiting)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        10, 6, 10, 6),
                                    child: ReceiptSlip(
                                      businessName: r.businessName,
                                      fiscalId: r.fiscalId,
                                      amount: r.amount,
                                      guideName: r.guideName,
                                      guidePhone: r.guidePhone,
                                      createdAt: r.createdAt,
                                      imageUrl: r.imageUrl,
                                      statusLabel: r.statusLabel,
                                      statusColor: _statusColor(r),
                                      note: r.note,
                                      compactImage: true,
                                      footer: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (r.isOverdue)
                                            Text(
                                              context.tr('requests.overdue'),
                                              style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          if (r.isPaid)
                                            Align(
                                              alignment:
                                                  Alignment.centerRight,
                                              child: FilledButton.icon(
                                                onPressed: () =>
                                                    _confirmReceived(r),
                                                icon: const Icon(Icons.check),
                                                label: Text(context
                                                    .tr('requests.received')),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      // 2-ci hissə: cavalandırılmış çek sorğuları.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        child: LuxuryCard(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
                          onTap: () => _openHistory(answeredAll),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 4, 10, 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.history,
                                      size: 18,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        context.tr(
                                            'receipts.answeredRequests'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${answeredAll.length}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      color: LuxuryColors.muted,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                              if (answered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 4, 14, 4),
                                  child: Text(
                                    context.tr('receipts.historyEmpty'),
                                  ),
                                )
                              else
                                for (final r in answered.take(2))
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    child: ReceiptHistoryTile(
                                      request: r,
                                      showGuideName: false,
                                      compact: true,
                                      onTap: () => openReceiptRequestDetail(
                                        context,
                                        r,
                                        showGuideName: false,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 16),
                      if (filtered.isEmpty)
                        AppEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: query.isEmpty
                              ? context.tr('receipts.empty')
                              : context.tr('receipts.noMatch'),
                        )
                      else
                        for (final t in filtered)
                          ReceiptListTile(transaction: t),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
