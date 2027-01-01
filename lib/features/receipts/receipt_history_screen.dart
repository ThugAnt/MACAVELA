import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';
import '../../models/receipt_request.dart';
import '../../models/sb_models.dart';
import 'receipt_slip.dart';

/// Cavablandırılmış çek sorğuları tarixçəsi: axtarış, təkliflər və
/// qısa yollar (təsdiqlənmiş / rədd edilmiş).
class ReceiptHistoryScreen extends StatefulWidget {
  const ReceiptHistoryScreen({
    super.key,
    required this.items,
    this.showGuideName = true,
  });

  /// Cavablandırılmış (pending olmayan) çek sorğuları.
  final List<ReceiptRequest> items;

  /// Mağaza sahibi ekranında bələdçinin adı göstərilir.
  final bool showGuideName;

  @override
  State<ReceiptHistoryScreen> createState() => _ReceiptHistoryScreenState();
}

class _ReceiptHistoryScreenState extends State<ReceiptHistoryScreen> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _query = '';
  String? _quick; // 'approved' | 'rejected'

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _matches(ReceiptRequest r, String q) {
    final hay = <String>[
      r.guideName,
      r.guidePhone,
      r.businessName,
      r.fiscalId,
      r.amount.toStringAsFixed(2),
      r.statusLabel,
      r.rejectReason,
      if (r.createdAt != null) dateText(r.createdAt),
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  List<ReceiptRequest> _filtered() {
    final q = _query.trim().toLowerCase();
    return widget.items.where((r) {
      if (_quick == 'approved' && r.isRejected) return false;
      if (_quick == 'rejected' && !r.isRejected) return false;
      if (q.isEmpty) return true;
      return _matches(r, q);
    }).toList();
  }

  List<String> _suggestions(String q) {
    final out = <String>{};
    for (final r in widget.items) {
      final fields = <String>[
        r.fiscalId,
        r.amount.toStringAsFixed(2),
        widget.showGuideName ? r.guideName : r.businessName,
        widget.showGuideName ? r.businessName : r.guideName,
      ];
      for (final f in fields) {
        final lower = f.toLowerCase();
        if (f.isNotEmpty && lower.contains(q) && lower != q) {
          out.add(f);
        }
      }
      if (out.length >= 6) break;
    }
    return out.take(6).toList();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final filtered = _filtered();
    final showSuggestions = _focus.hasFocus && q.isNotEmpty;
    final suggestions = showSuggestions ? _suggestions(q) : const <String>[];

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('receipts.historyTitle'))),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              controller: _search,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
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
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(26),
                  borderSide: BorderSide(color: scheme.primary, width: 1.4),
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
                                _focus.unfocus();
                              },
                            ),
                        ],
                      ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(context.tr('receipts.quickApproved')),
                  selected: _quick == 'approved',
                  onSelected: (on) =>
                      setState(() => _quick = on ? 'approved' : null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(context.tr('receipts.quickRejected')),
                  selected: _quick == 'rejected',
                  onSelected: (on) =>
                      setState(() => _quick = on ? 'rejected' : null),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        q.isEmpty && _quick == null
                            ? context.tr('receipts.historyEmpty')
                            : context.tr('receipts.noMatch'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) => ReceiptHistoryTile(
                      request: filtered[i],
                      showGuideName: widget.showGuideName,
                      onTap: () => openReceiptRequestDetail(
                        context,
                        filtered[i],
                        showGuideName: widget.showGuideName,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Çek sorğusunun geniş məlumat ekranını açır.
Future<void> openReceiptRequestDetail(
  BuildContext context,
  ReceiptRequest request, {
  bool showGuideName = true,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ReceiptRequestDetailScreen(
        request: request,
        showGuideName: showGuideName,
      ),
    ),
  );
}

/// Tarixçədə bir çek sorğusu kartı (kiçik və tam görünüş).
class ReceiptHistoryTile extends StatelessWidget {
  const ReceiptHistoryTile({
    super.key,
    required this.request,
    this.showGuideName = true,
    this.compact = false,
    this.onTap,
  });

  final ReceiptRequest request;
  final bool showGuideName;
  final bool compact;
  final VoidCallback? onTap;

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
    final r = request;
    final title = showGuideName
        ? (r.guideName.isEmpty ? context.tr('profile.guide') : r.guideName)
        : r.businessName;
    final color = _statusColor();
    final line = <String>[
      if (showGuideName && r.businessName.isNotEmpty) r.businessName,
      moneyText(r.amount),
      r.statusLabel,
      if (r.createdAt != null) dateText(r.createdAt),
    ].join(' · ');

    return LuxuryCard(
      padding: EdgeInsets.zero,
      margin: EdgeInsets.only(bottom: compact ? 6 : 8),
      radius: compact ? 14 : LuxuryRadii.lg,
      shadow: !compact,
      blur: compact ? 8 : 16,
      onTap: onTap,
      child: ListTile(
        dense: compact,
        visualDensity: compact ? VisualDensity.compact : null,
        leading: Icon(
          r.isRejected ? Icons.cancel_outlined : Icons.check_circle_outline,
          color: color,
          size: compact ? 20 : 24,
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: compact ? 13 : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              line,
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (!compact && r.isRejected && r.rejectReason.isNotEmpty)
              Text(
                context.tr('requests.reason', {'reason': r.rejectReason}),
                style: TextStyle(color: scheme.error),
              ),
          ],
        ),
      ),
    );
  }
}

/// Çek sorğusunun geniş görünüşü: çekin şəkillə məlumatları.
class ReceiptRequestDetailScreen extends StatelessWidget {
  const ReceiptRequestDetailScreen({
    super.key,
    required this.request,
    this.showGuideName = true,
  });

  final ReceiptRequest request;
  final bool showGuideName;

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
    final r = request;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('receipt.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          ReceiptSlip(
            businessName: r.businessName,
            fiscalId: r.fiscalId,
            amount: r.amount,
            guideName: r.guideName,
            guidePhone: r.guidePhone,
            createdAt: r.createdAt,
            imageUrl: r.imageUrl,
            statusLabel: r.statusLabel,
            statusColor: _statusColor(),
            note: r.note,
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (r.isRejected && r.rejectReason.isNotEmpty)
                  Text(
                    context.tr('requests.reason', {'reason': r.rejectReason}),
                    style: TextStyle(color: scheme.error),
                  ),
                if (r.dueAt != null && !r.isCompleted)
                  Text(
                    context.tr('requests.dueDate',
                        {'date': dateText(r.dueAt)}),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (r.isOverdue)
                  Text(
                    context.tr('requests.overdue'),
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
