import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../data/repository.dart';
import '../../models/guide_transaction.dart';
import 'receipt_pdf.dart';
import 'receipt_tile.dart';

/// Çeklər bölməsi: keçmiş əməliyyatlar, axtarış və PDF yükləmə.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _exporting = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<GuideTransaction> _filter(List<GuideTransaction> items) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return items;
    return items.where((t) {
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
        load: Repository.transactions,
        builder: (context, items) {
          final sorted = <GuideTransaction>[...items]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          final filtered = _filter(sorted);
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
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _query.trim().isEmpty
                                ? context.tr('receipts.empty')
                                : context.tr('receipts.noMatch'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1),
                        itemBuilder: (context, i) =>
                            ReceiptListTile(transaction: filtered[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
