import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
import '../../data/app_events.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';
import '../../models/receipt_request.dart';
import '../../data/receipt_requests_api.dart';
import '../receipts/my_receipt_requests_screen.dart';
import '../receipts/receipt_slip.dart';
import 'receipt_pdf.dart';
import 'receipt_tile.dart';

enum _Period { all, month, quarter, year }

/// Çeklər bölməsi: keçmiş əməliyyatlar, axtarış, filtrlər və PDF yükləmə.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  /// Status filtrləri həmişə eyni sıra ilə göstərilir.
  static const List<String> _statuses = <String>[
    'pending',
    'approved',
    'paid',
    'rejected',
  ];

  final TextEditingController _search = TextEditingController();
  String _query = '';
  String? _status;
  _Period _period = _Period.all;
  bool _byAmount = false;
  bool _exporting = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<GuideTransaction>> _load() async {
    final items = await Repository.transactions();
    await AppEvents.checkNewReceipts(items);
    return items;
  }

  List<GuideTransaction> _filter(List<GuideTransaction> items) {
    final query = _query.trim().toLowerCase();
    final now = DateTime.now();
    return items.where((t) {
      if (_status != null && t.status != _status) return false;
      if (!_inPeriod(t.createdAt, now)) return false;
      if (query.isEmpty) return true;
      final haystack = <String>[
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
      return haystack.contains(query);
    }).toList();
  }

  bool _inPeriod(DateTime date, DateTime now) {
    return switch (_period) {
      _Period.all => true,
      _Period.month => date.year == now.year && date.month == now.month,
      _Period.quarter => date.isAfter(now.subtract(const Duration(days: 90))),
      _Period.year => date.year == now.year,
    };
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AsyncView<List<GuideTransaction>>(
        load: _load,
        builder: (context, items) {
          final sorted = <GuideTransaction>[...items]..sort(
              _byAmount
                  ? (a, b) => b.grossAmount.qepik.compareTo(a.grossAmount.qepik)
                  : (a, b) => b.createdAt.compareTo(a.createdAt),
            );
          final filtered = _filter(sorted);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 10, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('receipts.header'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    PillBadge(
                      label: context.tr('receipts.count', {
                        'count': '${filtered.length}',
                      }),
                      color: LuxuryColors.goldSoft,
                    ),
                    const SizedBox(width: 4),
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
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                child: Text(
                  context.tr('receipts.hint'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: context.tr('receipts.searchHint'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('receipts.searchClear'),
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    filled: true,
                    fillColor: const Color(0x0DFFFFFF),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(LuxuryRadii.md),
                      borderSide:
                          const BorderSide(color: LuxuryColors.cardBorder),
                    ),
                  ),
                ),
              ),
              _filters(context),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 120),
                  children: [
                    const _MyReceiptRequestsSection(),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 36,
                        ),
                        child: Column(
                          children: [
                            const IconBadge(
                              icon: Icons.receipt_long_outlined,
                              size: 64,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _query.trim().isEmpty &&
                                      _status == null &&
                                      _period == _Period.all
                                  ? context.tr('receipts.empty')
                                  : context.tr('receipts.noMatch'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      )
                    else
                      LuxuryCard(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < filtered.length; i++) ...[
                              if (i > 0)
                                const Divider(height: 1, indent: 72),
                              ReceiptListTile(transaction: filtered[i]),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Filtrləri alt-alta yox, sağa-sola sürüşən bir sıra kimi göstərir.
  Widget _chipRow(List<Widget> chips) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final chip in chips)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: chip,
            ),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _chipRow([
            ChoiceChip(
              label: Text(context.tr('receipts.filterAll')),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null),
            ),
            for (final status in _statuses)
              ChoiceChip(
                label: Text(context.tr('status.$status')),
                selected: _status == status,
                onSelected: (on) =>
                    setState(() => _status = on ? status : null),
              ),
          ]),
          const SizedBox(height: 6),
          _chipRow([
            for (final period in _Period.values)
              ChoiceChip(
                label: Text(context.tr(_periodKey(period))),
                selected: _period == period,
                onSelected: (_) => setState(() => _period = period),
              ),
            FilterChip(
              avatar: Icon(
                _byAmount ? Icons.sort : Icons.sort_outlined,
                size: 18,
              ),
              label: Text(context.tr('receipts.sortAmount')),
              selected: _byAmount,
              onSelected: (on) => setState(() => _byAmount = on),
            ),
          ]),
        ],
      ),
    );
  }

  String _periodKey(_Period period) => switch (period) {
        _Period.all => 'receipts.periodAll',
        _Period.month => 'receipts.periodMonth',
        _Period.quarter => 'receipts.periodQuarter',
        _Period.year => 'receipts.periodYear',
      };
}

/// Bələdçinin çek sorğuları — ayrıca yuxarı düymə deyil, çeklər
/// bölməsinin öz içində göstərilir.
class _MyReceiptRequestsSection extends StatefulWidget {
  const _MyReceiptRequestsSection();

  @override
  State<_MyReceiptRequestsSection> createState() =>
      _MyReceiptRequestsSectionState();
}

class _MyReceiptRequestsSectionState extends State<_MyReceiptRequestsSection> {
  late Future<List<ReceiptRequest>> _future = ReceiptRequestsApi.myRequests();
  bool _busy = false;

  void _reload() {
    setState(() => _future = ReceiptRequestsApi.myRequests());
  }

  Future<void> _openAll() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MyReceiptRequestsScreen(),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _confirmReceived(ReceiptRequest r) async {
    setState(() => _busy = true);
    try {
      await ReceiptRequestsApi.confirmReceived(r.id);
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ReceiptRequestsApi.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color _statusColor(ReceiptRequest r) {
    switch (r.status) {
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
    return FutureBuilder<List<ReceiptRequest>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        if (snap.hasError) {
          return const SizedBox.shrink();
        }
        final items = snap.data ?? const <ReceiptRequest>[];
        if (items.isEmpty) {
          return const SizedBox.shrink();
        }
        final active = items
            .where((r) => !r.isCompleted && !r.isRejected)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('requests.mineCount',
                          {'count': '${items.length}'}),
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: _openAll,
                    child: Text(context.tr('receipts.filterAll')),
                  ),
                ],
              ),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (active.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(context.tr('requests.noneActive')),
              )
            else
              for (final r in active.take(3))
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (r.isOverdue)
                          Text(
                            context.tr('requests.overdue'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (r.isPaid)
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: () => _confirmReceived(r),
                              icon: const Icon(Icons.check),
                              label: Text(context.tr('requests.received')),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            const Divider(height: 20),
          ],
        );
      },
    );
  }
}
